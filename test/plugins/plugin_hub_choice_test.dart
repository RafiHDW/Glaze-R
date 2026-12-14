import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/plugins/compat/tavo/tavo_hub.dart';
import 'package:glaze_flutter/features/plugins/models/installed_plugin.dart';
import 'package:glaze_flutter/features/plugins/providers/plugin_hub_provider.dart';
import 'package:glaze_flutter/features/plugins/providers/plugin_library_provider.dart';
import 'package:glaze_flutter/features/plugins/screens/plugin_hub_link_offer.dart';
import 'package:glaze_flutter/features/plugins/services/plugin_package_reader.dart';
import 'package:glaze_flutter/features/plugins/services/plugin_store.dart';

import '../helpers/pump_localized.dart';
import 'plugin_package_test.dart' show manifest, packageFiles, zip;

class _Hub extends TavoHubClient {
  int calls = 0;

  @override
  Future<Map<String, TavoHubPlugin>> lookup(Iterable<String> packageIds) async {
    if (++calls == 1) throw const SocketException('offline');
    final id = packageIds.single;
    return {
      id: TavoHubPlugin(
        slug: 'quick-note',
        packageId: id,
        name: 'Note',
        version: '2.0.0',
        author: ' EXAMPLE ',
      ),
    };
  }
}

class _MemoryStore extends PluginStore {
  _MemoryStore(this.plugin) : super(root: '', dataRoot: '');
  InstalledPlugin plugin;

  @override
  Future<void> clearTemporaryFiles() async {}

  @override
  Future<List<InstalledPlugin>> loadAll() async => [plugin];

  @override
  Future<void> save(InstalledPlugin next) async => plugin = next;
}

void main() {
  for (final follow in [true, false]) {
    test(
      'file import persists follow=$follow across reload and replacement',
      () async {
        final temp = await Directory.systemTemp.createTemp('hub_choice');
        addTearDown(() => temp.delete(recursive: true));
        final store = PluginStore.inAppData(temp.path);
        final container = ProviderContainer.test(
          overrides: [
            pluginStoreProvider.overrideWith((_) async => store),
            tavoHubClientProvider.overrideWithValue(_Hub()..calls = 1),
          ],
        );
        await container.read(pluginLibraryProvider.future);
        final library = container.read(pluginLibraryProvider.notifier);
        final file = File('${temp.path}/note.glzp');
        await file.writeAsBytes(zip(packageFiles(m: manifest())));
        final first = await library.install(await file.readAsBytes());
        final installed = await library.install(await file.readAsBytes());
        await library.recordHubChoice(first, follow ? null : 'stale');
        expect((await store.loadAll()).single.canOfferHubUpdates, isTrue);
        await library.setEnabled(installed.id, false);
        await library.recordHubChoice(installed, follow ? 'quick-note' : null);
        final saved = (await store.loadAll()).single;
        expect(saved.hubSlug, follow ? 'quick-note' : null);
        expect(saved.hubDeclined, !follow);
        expect(saved.revoked, contains('composer'));
        expect(saved.grants, isEmpty);
        expect(saved.enabled, isFalse);
        final duplicate = await library.install(await file.readAsBytes());
        expect(duplicate.canOfferHubUpdates, isFalse);
        final updates = await container.read(pluginHubUpdatesProvider.future);
        expect(updates.containsKey(installed.id), follow);
        expect((await store.loadAll()).single.manifest.version, '1.0.0');
      },
    );

    testWidgets('offline retry and explicit follow=$follow', (tester) async {
      final store = _MemoryStore(
        InstalledPlugin(
          manifest: readPluginPackage(
            zip(packageFiles(m: manifest())),
          ).manifest,
          directory: '',
          enabled: true,
          installedAt: 0,
          revoked: const {'composer'},
        ),
      );
      final hub = _Hub();
      const host = Key('hub-offer-host');
      late WidgetRef ref;
      late BuildContext context;
      await pumpLocalized(
        tester,
        Consumer(
          builder: (ctx, r, _) {
            context = ctx;
            ref = r;
            return const SizedBox(key: host);
          },
        ),
        locale: Locale(follow ? 'en' : 'ru'),
        surfaceSize: follow ? const Size(360, 780) : const Size(1200, 800),
        overrides: [
          pluginStoreProvider.overrideWith((_) async => store),
          tavoHubClientProvider.overrideWithValue(hub),
        ],
      );
      // Asset loading uses real time and may outlast pumpLocalized's frames
      // on a busy runner. Wait for the localized Consumer before using ref.
      await tester.runAsync(() async {
        final elapsed = Stopwatch()..start();
        while (find.byKey(host).evaluate().isEmpty &&
            elapsed.elapsed < const Duration(seconds: 5)) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(Duration.zero);
        }
      });
      expect(find.byKey(host), findsOneWidget);
      await ref.read(pluginLibraryProvider.future);
      if (!context.mounted) return;
      await offerHubUpdates(context, ref, store.plugin);
      expect(store.plugin.canOfferHubUpdates, isTrue);
      expect(hub.calls, 1);
      if (!context.mounted) return;
      final dismissed = offerHubUpdates(context, ref, store.plugin);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await dismissed;
      expect(store.plugin.canOfferHubUpdates, isTrue);
      if (!context.mounted) return;
      final offer = offerHubUpdates(context, ref, store.plugin);
      await tester.pumpAndSettle();
      expect(find.textContaining('EXAMPLE'), findsOneWidget);
      expect(
        find.textContaining(
          follow
              ? 'Each update needs your confirmation'
              : 'Каждое обновление требует подтверждения',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(follow ? 'Yes' : 'Нет'));
      await tester.pumpAndSettle();
      await offer;
      expect(store.plugin.hubSlug, follow ? 'quick-note' : null);
      expect(store.plugin.hubDeclined, !follow);
      expect(store.plugin.revoked, {'composer'});
      expect(store.plugin.enabled, isTrue);
      if (!context.mounted) return;
      await offerHubUpdates(context, ref, store.plugin);
      expect(hub.calls, 3);
    });
  }
}
