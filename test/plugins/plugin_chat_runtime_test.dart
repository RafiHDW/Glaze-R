import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/chat/bridge/chat_bridge_controller.dart';
import 'package:glaze_flutter/features/plugins/models/installed_plugin.dart';
import 'package:glaze_flutter/features/plugins/services/plugin_manifest_parser.dart';
import 'package:glaze_flutter/features/plugins/runtime/plugin_bridge_service.dart';
import 'package:glaze_flutter/features/plugins/runtime/plugin_chat_runtime.dart';
import 'package:glaze_flutter/features/plugins/widgets/plugin_layer.dart';

/// A page that records the bodies it runs and answers them from [answer].
class _FakePage implements InAppWebViewController {
  _FakePage(this.answer);

  final Object? Function(String body, Map<String, dynamic> arguments) answer;

  @override
  Future<CallAsyncJavaScriptResult?> callAsyncJavaScript({
    required String functionBody,
    Map<String, dynamic> arguments = const <String, dynamic>{},
    ContentWorld? contentWorld,
  }) async => CallAsyncJavaScriptResult(
    value: answer(functionBody, arguments),
    error: null,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Service implements PluginBridgeService {
  final disabled = <String>{};
  final denied = <String>{};

  @override
  InstalledPlugin? Function(String) get pluginById =>
      (id) => InstalledPlugin(
        manifest: parsePluginManifest({
          'format': 1,
          'id': 'test.$id',
          'name': 'Test',
          'version': '1.0.0',
          'permissions': ['generate'],
        }),
        directory: '/nowhere',
        enabled: !disabled.contains(id),
        installedAt: 0,
        revoked: denied.contains(id) ? {'generate'} : {},
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Map<String, Object?> _plugin(String id, {bool onePage = false}) => {
  'pluginId': id,
  'onePage': onePage,
  'panels': [
    {'id': 'p', 'placement': 'chat'},
  ],
};

void main() {
  late List<String> log;
  late _Service service;
  void Function()? onIntercept;
  var cancel = false;
  setUp(() {
    onIntercept = null;
    cancel = false;
  });
  late PluginChatRuntime runtime;

  /// A page running `intercept` the way the host does: appends its own tag
  /// for each plugin it is asked to run.
  Object? Function(String, Map<String, dynamic>) page(
    String name,
  ) => (body, args) {
    if (body.contains('setup(')) return 1;
    if (body.contains('intercept(')) {
      final only = (args['only'] as List?)?.cast<String>();
      log.add('$name:${only?.join(',')}');
      onIntercept?.call();
      final payload = args['payload'] as Map;
      return {
        'text':
            '${payload['text']}${only?.map((id) => '[$id]').join() ?? '[all]'}',
        'cancelled': cancel,
        'contexts': [
          {'pluginId': 'unknown', 'role': 'user', 'text': 'fake'},
          if (name == 'layer')
            {'pluginId': 'a', 'role': 'user', 'text': 'wrong page'},
          for (final id in only ?? const <String>[])
            {'pluginId': id, 'text': 'note $id', 'role': 'system'},
        ],
      };
    }
    if (body.contains('runAction(')) {
      log.add('$name:action:${args['pluginId']}');
      return {'ok': true};
    }
    return true;
  };

  Future<void> start({required bool withLayer}) async {
    log = [];
    final chat = ChatBridgeController(_FakePage(page('chat')));
    final layer = withLayer
        ? PluginLayerController(_FakePage(page('layer')))
        : null;
    runtime = PluginChatRuntime(
      bridge: chat,
      layer: layer,
      service: service = _Service(),
      chatId: () => 's1',
      onCancelledSend: (_) {},
    );
    await runtime.setup({
      'plugins': [
        _plugin('a'),
        _plugin('t', onePage: true),
        _plugin('u', onePage: true),
        _plugin('b'),
      ],
    });
  }

  test(
    'skip disabled and revoked plugins before invoking either page',
    () async {
      await start(withLayer: true);
      service.disabled.add('t');
      service.denied.add('b');
      final result = await runtime.prepareGeneration(
        'x',
        source: 'reply',
        generationId: 'g',
      );
      expect(result.text, 'x[a][u]');
      expect(result.contexts.map((c) => c.pluginId), ['a', 'u']);
    },
  );

  test(
    'discard cancelled and revoked replies, retry with fresh contexts',
    () async {
      await start(withLayer: true);
      Future<List<String>> notes(String id) async =>
          (await runtime.prepareGeneration(
            'x',
            source: 'reply',
            generationId: id,
          )).contexts.map((c) => c.pluginId).toList();
      cancel = true;
      expect(await notes('1'), isEmpty);
      cancel = false;
      onIntercept = () => service.disabled.add('a');
      expect(await notes('2'), isEmpty);
      onIntercept = null;
      expect(await notes('3'), ['t', 'u', 'b']);
      runtime.dispose();
      expect(await notes('4'), isEmpty);
    },
  );

  test('hooks run in plugin order across the two pages', () async {
    await start(withLayer: true);
    final result = await runtime.prepareGeneration(
      'x',
      source: 'reply',
      generationId: 'g',
    );
    expect(result.text, 'x[a][t][u][b]');
    // Each page's contexts, in plugin order.
    expect(result.contexts.map((c) => '${c.pluginId}:${c.role}:${c.text}'), [
      'a:system:note a',
      't:system:note t',
      'u:system:note u',
      'b:system:note b',
    ]);
    expect(log, ['chat:a', 'layer:t,u', 'chat:b']);
  });

  test('actions go to the page running the main script', () async {
    await start(withLayer: true);
    await runtime.runAction('t', 'action:composer:go');
    await runtime.runAction('a', 'action:composer:go');
    expect(log, ['layer:action:t', 'chat:action:a']);
  });

  test('without a plugin layer everything is in the chat page', () async {
    await start(withLayer: false);
    final result = await runtime.prepareGeneration(
      'x',
      source: 'reply',
      generationId: 'g',
    );
    expect(result.text, 'x[a][t][u][b]');
    await runtime.runAction('t', 'action:composer:go');
    expect(log, ['chat:a,t,u,b', 'chat:action:t']);
  });
}
