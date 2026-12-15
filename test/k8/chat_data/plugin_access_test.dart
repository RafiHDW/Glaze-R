import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/features/plugins/compat/tavo/tavo_manifest_converter.dart';
import 'package:glaze_flutter/features/plugins/models/installed_plugin.dart';
import 'package:glaze_flutter/features/plugins/providers/plugin_library_provider.dart';

import 'package:glaze_flutter/features/plugins/services/plugin_permission_settler.dart';
import 'plugin_fixture.dart';

/// Upstream hydall/Glaze #913, with one rule on top: nothing newly found is
/// ever reached through a permission the user gave before it was known.
void main() {
  late PluginFixture fx;
  setUp(() => fx = PluginFixture.create());
  tearDown(() => fx.dispose());

  const id = 'com.example.radio';
  const host = 'api.radio.io';

  test(
    'sync preserves local denials and queues new hosts without trusting remote consent',
    () async {
      final installed = await fx.store.install(PluginFixture.native());
      await fx.store.save(
        installed.copyWith(
          revoked: const {},
          blockedHosts: const {'api.notes.io'},
        ),
      );
      final settler = PluginPermissionSettler(fx.store);
      final before = await settler.capture();
      await fx.store.install(
        PluginFixture.native(hosts: const ['api.notes.io', 'extra.notes.io']),
      );
      final incoming = (await fx.store.readRecords()).single;
      incoming['networkHosts'] = null;
      incoming['blockedHosts'] = <String>[];
      incoming[kPluginReviewKey] = {
        'hosts': ['foreign.io'],
      };
      await settler.writeSettled(Future.value([incoming]), before);
      final result = (await fx.store.loadAll()).single;
      expect(result.review.hosts, {'extra.notes.io'});
      expect(result.allowsHost('extra.notes.io'), isFalse);
      expect(result.allowsHost('api.notes.io'), isFalse);
      expect(kPluginPermissionFields, contains(kPluginReviewKey));
    },
  );

  group('reading hosts off scripts', () {
    test('keeps absolute internet hosts only, once each', () {
      expect(
        inferTavoHosts([
          "fetch('https://api.vkeys.cn/v2?q=1');",
          'new WebSocket("wss://Live.Host.io:8443/x")',
          '<svg xmlns="http://www.w3.org/2000/svg"> https://www.w3.org/x',
          'https://api.example.com/ https://localhost:3000/ https://10.0.0.2/',
          'http://plain.host.ru/ https://nas.local/ https://box.lan/',
          r'fetch(`https://${region}.cdn.io/a`); fetch("https://api.vkeys.cn/")',
          "fetch('https://user@evil.io/')",
        ]),
        ['api.vkeys.cn', 'live.host.io'],
      );
    });

    test('a request to a named host is the network permission', () {
      expect(inferTavoPermissions(["fetch('https://a.io/x')"]), {'network'});
      expect(inferTavoPermissions(["const site = 'https://a.io/x'"]), isEmpty);
      expect(inferTavoPermissions(["fetch('ui/data.json')"]), isEmpty);
    });

    test('is bounded', () {
      final many = [for (var i = 0; i < 200; i++) '"https://h$i.io/"'].join();
      expect(inferTavoHosts([many]), hasLength(kMaxInferredHosts));
    });

    test('goes after the hosts already listed', () {
      expect(
        mergeInferredHosts(
          [
            'a.com',
            {'host': 'B.com', 'description': 'b'},
          ],
          ['b.com', 'c.com'],
        ),
        hasLength(3),
      );
    });
  });

  group('a fresh install', () {
    test('shows the found hosts and reaches none of them', () async {
      final x = await fx.store.install(PluginFixture.tavo());
      expect(x.manifest.hosts, [host]);
      expect(x.hostsFoundInCode, {host});
      expect(x.review.isEmpty, isTrue);
      expect(x.allows('network'), isFalse);
      // Switching the internet on is not agreeing to every host.
      final on = x.copyWith(revoked: const {});
      expect(on.allowsHost(host), isFalse);
      expect(on.copyWith(networkHosts: () => {host}).allowsHost(host), isTrue);
    });

    test('a native manifest keeps declaring its own hosts', () async {
      final x = await fx.store.install(PluginFixture.native());
      expect(x.hostsFoundInCode, isEmpty);
      expect(x.copyWith(revoked: const {}).allowsHost('api.notes.io'), isTrue);
    });
  });

  group('a package converted before hosts were read', () {
    Future<InstalledPlugin> migrate(
      InstalledPlugin Function(InstalledPlugin) choices, {
      Set<String> without = const {},
    }) async {
      final x = await fx.store.install(PluginFixture.tavo());
      await fx.store.save(choices(x));
      await fx.asConvertedBefore(id, permissions: without);
      return fx.reload(id);
    }

    test(
      'listed hosts: the mode and typed hosts stay, finds are off',
      () async {
        final x = await migrate(
          (x) => x.copyWith(
            revoked: const {},
            networkHosts: () => const {'mine.io'},
            localNetwork: true,
          ),
        );
        expect(x.networkHosts, {'mine.io'});
        expect(x.localNetwork, isTrue);
        expect(x.allowsHost('mine.io'), isTrue);
        expect(x.allowsHost(host), isFalse);
        expect(x.review.hosts, {host});
        // Not read again, not lost.
        expect((await fx.reload(id)).review.hosts, {host});
      },
    );

    test('a host the user typed before is not asked about', () async {
      final x = await migrate(
        (x) => x.copyWith(revoked: const {}, networkHosts: () => const {host}),
      );
      expect(x.review.isEmpty, isTrue);
      expect(x.allowsHost(host), isTrue);
    });

    test('any address: the grant does not cover the finds', () async {
      final x = await migrate(
        (x) => x.copyWith(revoked: const {}, networkHosts: () => null),
      );
      expect(x.networkHosts, isNull, reason: 'the stored mode is kept');
      expect(x.networkAwaitsReview, isTrue);
      expect(x.allowsHost(host), isFalse);
      // The runtime is handed a list, never "anything".
      expect(x.allowedHosts, isNotNull);
      expect((await fx.reload(id)).allowsHost(host), isFalse);
    });

    test('a permission found only now arrives off', () async {
      final x = await migrate(
        (x) => x.copyWith(revoked: const {}, networkHosts: () => null),
        without: {'network'},
      );
      expect(x.revoked, {'network'});
      expect(x.review.permissions, {'network'});
    });

    test('reading the manifest alone does not use up the finding', () async {
      final x = await fx.store.install(PluginFixture.tavo());
      await fx.store.save(x.copyWith(revoked: const {}));
      await fx.asConvertedBefore(id);
      // What a backup or sync does before the library is loaded.
      final stored = await fx.store.readManifest(fx.store.packageDir(id));
      expect(stored.hosts, isEmpty);
      expect((await fx.reload(id)).review.hosts, {host});
    });

    test('nothing new asks for nothing', () async {
      await fx.store.install(
        PluginFixture.tavo(permissions: const ['input'], main: 'let a = 1;'),
      );
      await fx.asConvertedBefore(id);
      expect((await fx.reload(id)).review.isEmpty, isTrue);
    });
  });

  group('an update', () {
    test('new hosts start off behind internet that is on', () async {
      final x = await fx.store.install(PluginFixture.native());
      await fx.store.save(x.copyWith(revoked: const {}));
      final next = await fx.store.install(
        PluginFixture.native(
          version: '1.1.0',
          hosts: const ['api.notes.io', 'ads.io'],
        ),
      );
      expect(next.allowsHost('api.notes.io'), isTrue);
      expect(next.allowsHost('ads.io'), isFalse);
      expect(next.review.hosts, {'ads.io'});
      expect((await fx.reload(next.id)).allowsHost('ads.io'), isFalse);
    });

    test('the same under any address', () async {
      final x = await fx.store.install(PluginFixture.native());
      await fx.store.save(
        x.copyWith(revoked: const {}, networkHosts: () => null),
      );
      final next = await fx.store.install(
        PluginFixture.native(hosts: const ['api.notes.io', 'ads.io']),
      );
      expect(next.allowsHost('ads.io'), isFalse);
      expect(next.allowsHost('api.notes.io'), isTrue);
    });

    test('a review left open keeps only what is still asked for', () async {
      final x = await fx.store.install(PluginFixture.native());
      await fx.store.save(x.copyWith(revoked: const {}));
      await fx.store.install(
        PluginFixture.native(hosts: const ['api.notes.io', 'ads.io']),
      );
      final back = await fx.store.install(PluginFixture.native());
      expect(back.review.isEmpty, isTrue);
    });
  });

  group('deciding', () {
    late ProviderContainer c;
    setUp(() => c = ProviderContainer(overrides: fx.overrides));
    tearDown(() => c.dispose());

    Future<PluginLibraryNotifier> pending({Set<String>? hosts}) async {
      final x = await fx.store.install(PluginFixture.tavo());
      await fx.store.save(
        x.copyWith(revoked: const {}, networkHosts: () => hosts),
      );
      await fx.asConvertedBefore(id);
      await c.read(pluginLibraryProvider.future);
      return c.read(pluginLibraryProvider.notifier);
    }

    test('denying an unrestricted grant narrows it for good', () async {
      final n = await pending();
      await n.finishAccessReview(id);
      final x = await fx.reload(id);
      expect(x.review.isEmpty, isTrue);
      expect(x.networkHosts, isEmpty);
      expect(x.allowsHost(host), isFalse);
    });

    test('keeping any address is an answer of its own', () async {
      final n = await pending();
      await n.setNetworkMode(id, PluginNetworkMode.any);
      await n.finishAccessReview(id);
      final x = await fx.reload(id);
      expect(x.networkHosts, isNull);
      expect(x.allowsHost(host), isTrue);
      expect(x.allowsHost('other.io'), isTrue);
    });

    test('one host on, the rest of the list as it was', () async {
      final n = await pending(hosts: const {'mine.io'});
      await n.setHostAllowed(id, host, true);
      await n.finishAccessReview(id);
      final x = await fx.reload(id);
      expect(x.networkHosts, {'mine.io', host});
      await n.setHostAllowed(id, host, false);
      expect((await fx.reload(id)).allowsHost(host), isFalse);
    });

    test('narrowing any address keeps hosts reviewed before', () async {
      final n = await pending();
      await n.setNetworkMode(id, PluginNetworkMode.any);
      await n.setNetworkMode(id, PluginNetworkMode.listed);
      expect((await fx.reload(id)).allowsHost(host), isTrue);
    });

    test('quick taps in a row are all kept', () async {
      final n = await pending(hosts: const {});
      await Future.wait([
        for (var i = 0; i < 12; i++) n.setHostAllowed(id, 'h$i.io', true),
        n.setHostAllowed(id, 'h3.io', false),
        n.finishAccessReview(id),
      ]);
      final x = await fx.reload(id);
      expect(x.networkHosts, hasLength(11));
      expect(x.allowsHost('h3.io'), isFalse);
      expect(x.review.isEmpty, isTrue);
    });

    test('other choices survive a decision', () async {
      final n = await pending(hosts: const {});
      await n.setEnabled(id, false);
      await n.setConfigValue(id, 'volume', 3);
      await n.finishAccessReview(id);
      final x = await fx.reload(id);
      expect(x.enabled, isFalse);
      expect(x.config, {'volume': 3});
    });
  });
}
