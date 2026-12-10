import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/models/api_config.dart';
import 'package:glaze_flutter/core/models/preset.dart';
import 'package:glaze_flutter/core/state/active_selection_provider.dart';
import 'package:glaze_flutter/features/chat/widgets/chat_quick_switchers.dart';
import 'package:glaze_flutter/features/presets/preset_list_provider.dart';
import 'package:glaze_flutter/features/settings/api_list_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubPresetList extends PresetListNotifier {
  _StubPresetList(this.items);

  final List<Preset> items;

  @override
  Future<List<Preset>> build() async => items;
}

class _StubApiList extends ApiListNotifier {
  _StubApiList(this.items);

  final List<ApiConfig> items;

  @override
  Future<List<ApiConfig>> build() async => items;
}

Future<ProviderContainer> _pumpTrigger(
  WidgetTester tester, {
  List<Preset> presets = const [],
  List<ApiConfig> configs = const [],
  required Future<void> Function(BuildContext context, WidgetRef ref) onTap,
}) async {
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [
      presetListProvider.overrideWith(() => _StubPresetList(presets)),
      apiListProvider.overrideWith(() => _StubApiList(configs)),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) {
              ref.watch(presetListProvider);
              ref.watch(apiListProvider);
              return ElevatedButton(
                onPressed: () => onTap(context, ref),
                child: const Text('open'),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('preset quick switcher activates tapped preset in one tap', (
    tester,
  ) async {
    final container = await _pumpTrigger(
      tester,
      presets: const [
        Preset(id: 'p1', name: 'Storyteller'),
        Preset(id: 'p2', name: 'Concise RP'),
      ],
      onTap: (context, ref) => showChatPresetSwitcher(
        context,
        ref,
        charId: 'c1',
        sessionId: 's1',
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Storyteller'), findsOneWidget);
    expect(find.text('Concise RP'), findsOneWidget);

    await tester.tap(find.text('Concise RP'));
    await tester.pumpAndSettle();

    expect(container.read(activePresetIdProvider), 'p2');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('activePresetId'), 'p2');
  });

  testWidgets('API quick switcher activates tapped config in one tap', (
    tester,
  ) async {
    final container = await _pumpTrigger(
      tester,
      configs: const [
        ApiConfig(
          id: 'a1',
          name: 'OpenAI',
          model: 'gpt-4o',
          endpoint: 'https://api.openai.com/v1',
        ),
        ApiConfig(
          id: 'a2',
          name: 'DeepSeek',
          model: 'deepseek-chat',
          endpoint: 'https://api.deepseek.com/v1',
        ),
      ],
      onTap: (context, ref) =>
          showChatApiSwitcher(context, ref, charId: 'c1'),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('OpenAI'), findsOneWidget);
    expect(find.text('DeepSeek'), findsOneWidget);

    await tester.tap(find.text('DeepSeek'));
    await tester.pumpAndSettle();

    expect(container.read(activeApiPresetIdProvider), 'a2');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('activeApiConfigId'), 'a2');
  });
}
