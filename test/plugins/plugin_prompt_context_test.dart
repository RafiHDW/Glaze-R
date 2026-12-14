import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/llm/prompt_builder.dart';
import 'package:glaze_flutter/core/models/api_config.dart';
import 'package:glaze_flutter/core/models/character.dart';
import 'package:glaze_flutter/core/models/chat_message.dart';
import 'package:glaze_flutter/core/models/preset.dart';
import 'package:glaze_flutter/core/plugins/plugin_hooks.dart';
import 'package:glaze_flutter/features/chat/providers/prompt_build_providers.dart';
import 'package:drift/native.dart';
import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/db/repositories/llm_request_capture_repo.dart';
import 'package:glaze_flutter/core/llm/history_assembler.dart';
import 'package:glaze_flutter/core/llm/request_tokens.dart';
import 'package:glaze_flutter/core/llm/transport/chat_transport_request.dart';
import 'package:glaze_flutter/core/llm/transport/openai_chat_transport.dart';
import 'package:glaze_flutter/core/llm/transport/llm_capture_context.dart';
import 'package:glaze_flutter/core/llm/transport/llm_request_capture.dart';
import 'package:glaze_flutter/features/chat/services/prompt_capture_view_service.dart';

void main() {
  test('a plugin context goes right after the chat history', () {
    // `event.addContext` from `generation:prepare` (Tavo's afterChatHistory).
    // The blocks go straight into the one request's inputs.
    final contexts = pluginContextBlocks(const [
      PluginPromptContext(
        pluginId: 'w',
        text: '[WARDROBE] note',
        role: 'system',
      ),
      PluginPromptContext(pluginId: 'w', text: 'rule', role: 'user'),
    ]);

    final result = buildPrompt(
      PromptPayload(
        character: Character(id: 'c1', name: 'Alice'),
        preset: const Preset(
          id: 'p1',
          name: 'Prompt',
          blocks: [
            PresetBlock(
              id: 'chat_history',
              name: 'History',
              role: 'system',
              content: '',
            ),
          ],
        ),
        history: const [
          ChatMessage(id: 'm1', role: 'assistant', content: 'First'),
          ChatMessage(id: 'm2', role: 'user', content: 'Last'),
        ],
        apiConfig: const ApiConfig(
          id: 'api',
          name: 'API',
          contextSize: 10000,
          maxTokens: 100,
        ),
        runtimePromptBlocks: contexts,
      ),
    );

    expect(result.messages.map((m) => '${m.role}:${m.content}').toList(), [
      'assistant:First',
      'user:Last',
      'system:[WARDROBE] note',
      'user:rule',
    ]);
  });

  test('plugin contexts are capped again on the Dart side', () {
    // The plugin's frame can answer without the SDK and its caps.
    final contexts = pluginContextsFrom([
      for (var i = 0; i < 12; i++)
        {'pluginId': 'a', 'text': 'note $i', 'role': 'system'},
      {'pluginId': 'b', 'text': 'x' * 30000, 'role': 'user'},
      {'pluginId': 'b', 'text': 'bad role', 'role': 'constructor'},
      {'pluginId': 'b', 'text': '   ', 'role': 'system'},
      {'pluginId': 'b', 'text': 'bad', 'role': 'user', 'position': 'deep'},
      {'text': 'unsigned', 'role': 'assistant'},
      'not a map',
    ]);
    expect(
      contexts.where((c) => c.pluginId == 'a'),
      hasLength(PluginPromptContext.maxPerHandler),
    );
    final b = contexts.where((c) => c.pluginId == 'b').toList();
    expect(b, hasLength(1));
    expect(b.single.text.length, PluginPromptContext.maxChars);
  });

  for (final fallback in [false, true]) {
    test('empty history, macros and fresh retry (fallback $fallback)', () {
      PromptResult build(List<RuntimePromptBlock> blocks) => buildPrompt(
        PromptPayload(
          character: Character(id: 'c', name: 'Alice'),
          preset: fallback
              ? null
              : const Preset(
                  id: 'p',
                  name: 'P',
                  blocks: [
                    PresetBlock(
                      id: 'chat_history',
                      name: 'History',
                      role: 'system',
                      content: '',
                    ),
                  ],
                ),
          history: const [],
          apiConfig: const ApiConfig(
            id: 'a',
            name: 'A',
            contextSize: 1150,
            maxTokens: 100,
          ),
          runtimePromptBlocks: blocks,
        ),
      );
      final result = build(
        pluginContextBlocks(const [
          PluginPromptContext(
            pluginId: 'w',
            text: '{{char}} {{.mood || calm}}',
            role: 'assistant',
          ),
        ]),
      );
      expect(result.messages.last.content, 'Alice calm');
      expect(result.messages.last.blockId, 'runtime_prompt:plugin:w:0');
      expect(
        result.breakdown.totalTokens,
        countRequestTokens(buildApiMessages(result.messages)),
      );
      expect(
        build([]).messages.any((m) => m.content.contains('calm')),
        isFalse,
      );
    });
  }

  test(
    'provider body matches inspector after trimming and macro expansion',
    () async {
      final result = buildPrompt(
        PromptPayload(
          character: Character(id: 'c', name: 'Alice'),
          preset: const Preset(
            id: 'p',
            name: 'P',
            blocks: [
              PresetBlock(
                id: 'chat_history',
                name: 'History',
                role: 'system',
                content: '',
              ),
              PresetBlock(
                id: 'tail',
                name: 'Tail',
                role: 'system',
                content: 'tail',
              ),
            ],
          ),
          history: [
            ChatMessage(id: 'old', role: 'assistant', content: 'old ' * 990),
            const ChatMessage(id: 'last', role: 'user', content: 'last'),
          ],
          apiConfig: const ApiConfig(
            id: 'a',
            name: 'A',
            contextSize: 1150,
            maxTokens: 100,
          ),
          runtimePromptBlocks: pluginContextBlocks([
            PluginPromptContext(
              pluginId: 'a',
              text: "{{char}} ${'tag ' * 150}",
              role: 'system',
            ),
            const PluginPromptContext(
              pluginId: 'b',
              text: 'answer',
              role: 'assistant',
            ),
            const PluginPromptContext(
              pluginId: 'b',
              text: 'question',
              role: 'user',
            ),
          ]),
        ),
      );
      final request = ChatTransportRequest(
        endpoint: 'https://example.test',
        apiKey: '',
        model: 'local',
        maxTokens: 100,
        temperature: 0.2,
        topP: 1,
        messages: buildApiMessages(result.messages),
        captureContext: const LlmCaptureContext(
          stage: 'chat',
          sessionId: 'session',
        ),
      );
      final sent = OpenAiChatTransport.buildBody(request)['messages'];
      expect(sent, [
        {'role': 'user', 'content': 'last'},
        {'role': 'system', 'content': "Alice ${('tag ' * 150).trim()}"},
        {'role': 'assistant', 'content': 'answer'},
        {'role': 'user', 'content': 'question'},
        {'role': 'system', 'content': 'tail'},
      ]);
      expect(
        result.breakdown.totalTokens,
        countRequestTokens(request.messages),
      );
      expect(result.breakdown.totalTokens, lessThanOrEqualTo(1050));
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final repo = LlmRequestCaptureRepo(db);
      addTearDown(() async {
        await repo.close();
        await db.close();
      });
      await repo.record(LlmRequestCapture.build(request, protocol: 'openai'));
      final capture = (await PromptCaptureViewService(
        repo,
      ).load('session')).single;
      expect(capture.messages, sent);
    },
  );
}
