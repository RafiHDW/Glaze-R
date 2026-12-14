import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/llm/history_assembler.dart';
import 'package:glaze_flutter/core/llm/macro_engine.dart';
import 'package:glaze_flutter/core/llm/macro_limits.dart';
import 'package:glaze_flutter/core/llm/memory_selector.dart';
import 'package:glaze_flutter/core/llm/prompt_builder.dart';
import 'package:glaze_flutter/core/llm/request_tokens.dart';
import 'package:glaze_flutter/core/models/api_config.dart';
import 'package:glaze_flutter/core/models/character.dart';
import 'package:glaze_flutter/core/models/chat_message.dart';
import 'package:glaze_flutter/core/models/lorebook.dart';
import 'package:glaze_flutter/core/models/memory_book.dart';
import 'package:glaze_flutter/core/models/persona.dart';
import 'package:glaze_flutter/core/models/preset.dart';
import 'package:glaze_flutter/features/chat/bridge/chat_message_mapper.dart';
import 'package:glaze_flutter/features/chat/services/continuation_message_merger.dart';
import 'package:glaze_flutter/features/chat/services/saved_message_writer.dart';
import 'package:glaze_flutter/features/chat/widgets/macro_limit_sheet.dart';

void main() {
  group('U3a chat vs global variable isolation', () {
    test('separate chats keep local variables isolated while sharing globals', () {
      final sharedGlobals = <String, String>{'era': 'winter', 'turn': '1'};
      final chatAVars = <String, String>{'mood': 'calm', 'hp': '10'};
      final chatBVars = <String, String>{'mood': 'tense', 'hp': '3'};

      final resultA = replaceMacros(
        '{{.mood}}|{{.hp -= 2}}{{.hp}}|{{\$turn++}}|{{setvar::secret::alpha}}',
        MacroContext(
          charName: 'Mira',
          userName: 'Ren',
          charId: 'char_a',
          sessionId: 'session_a',
          sessionVars: chatAVars,
          globalVars: sharedGlobals,
        ),
      );

      // Caller input maps are never mutated in place.
      expect(chatAVars, {'mood': 'calm', 'hp': '10'});
      expect(sharedGlobals, {'era': 'winter', 'turn': '1'});

      expect(resultA.text, 'calm|8|2|');
      expect(resultA.sessionVars['hp'], '8');
      expect(resultA.sessionVars['secret'], 'alpha');
      expect(resultA.globalVars['turn'], '2');
      expect(resultA.sessionVars.containsKey('turn'), isFalse);

      // Chat B reads the updated global state but never sees Chat A's local vars.
      final resultB = replaceMacros(
        '{{.mood}}|{{.hp}}|{{.secret || none}}|{{\$era}}:{{\$turn}}',
        MacroContext(
          charName: 'Mira',
          userName: 'Ren',
          charId: 'char_b',
          sessionId: 'session_b',
          sessionVars: chatBVars,
          globalVars: resultA.globalVars,
        ),
      );

      expect(resultB.text, 'tense|3|none|winter:2');
      expect(resultB.sessionVars.containsKey('secret'), isFalse);
      expect(resultB.sessionVars['hp'], '3');
    });

    test('deletevar and deleteglobalvar only affect their own scope', () {
      final result = replaceMacros(
        '{{deletevar::shared}}{{hasvar::shared}}/{{hasglobalvar::shared}} '
        '{{flushglobalvar::g}}{{hasglobalvar::g}}',
        const MacroContext(
          charName: 'Mira',
          userName: 'Ren',
          charId: 'c1',
          sessionId: 's1',
          sessionVars: {'shared': 'local', 'keep': '1'},
          globalVars: {'shared': 'global', 'g': 'yes'},
        ),
      );

      expect(result.text, 'false/true false');
      expect(result.sessionVars, {'keep': '1'});
      expect(result.globalVars, {'shared': 'global'});
    });
  });

  group('U3a fallback operators, lazy evaluation, and edge cases', () {
    test('|| vs ?? handle missing, empty, zero, off, and false accurately', () {
      final result = replaceMacros(
        [
          '{{.missing || def}}',
          '{{.missing ?? def}}',
          '{{.empty || def}}',
          '{{.empty ?? def}}',
          '{{.zero || def}}',
          '{{.zero ?? def}}',
          '{{.off || def}}',
          '{{.off ?? def}}',
          '{{.falseVal || def}}',
          '{{.falseVal ?? def}}',
        ].join('|'),
        const MacroContext(
          charName: 'Mira',
          userName: 'Ren',
          charId: 'c1',
          sessionId: 's1',
          sessionVars: {
            'empty': '',
            'zero': '0',
            'off': 'OFF',
            'falseVal': 'False',
          },
        ),
      );

      expect(
        result.text,
        'def|def|def||def|0|def|OFF|def|False',
      );
    });

    test('short-circuiting || / ?? / ||= / ??= does not evaluate RHS side effects', () {
      final result = replaceMacros(
        '{{.present || {{.sideA = hit}}}}|'
        '{{.zero ?? {{.sideB = hit}}}}|'
        '{{.present ||= {{.sideC = hit}}}}|'
        '{{.zero ??= {{.sideD = hit}}}}',
        const MacroContext(
          charName: 'Mira',
          userName: 'Ren',
          charId: 'c1',
          sessionId: 's1',
          sessionVars: {'present': 'ok', 'zero': '0'},
        ),
      );

      expect(result.text, 'ok|0|ok|0');
      expect(result.varsChanged, isFalse);
      expect(result.sessionVars, {'present': 'ok', 'zero': '0'});
    });

    test('malformed and unsupported expressions degrade safely without throwing', () {
      const input =
          'start {{.}} {{.123}} {{.bad-}} {{.x++ extra}} {{unknown_macro::1}} '
          '{{if 1}}unclosed';
      final result = replaceMacros(
        input,
        const MacroContext(
          charName: 'Mira',
          userName: 'Ren',
          charId: 'c1',
          sessionId: 's1',
        ),
      );

      expect(result.text, input);
      expect(result.varsChanged, isFalse);
    });

    test('multiline conditional whitespace differs between {{if}} and {{#if}}', () {
      const template =
          'A:[{{if .show}}\n'
          '    first line\n'
          '      indented\n'
          '{{/if}}]\n'
          'B:[{{#if .show}}\n'
          '    first line\n'
          '      indented\n'
          '{{/if}}]';

      final result = replaceMacros(
        template,
        const MacroContext(
          charName: 'Mira',
          userName: 'Ren',
          charId: 'c1',
          sessionId: 's1',
          sessionVars: {'show': 'yes'},
        ),
      );

      expect(
        result.text,
        'A:[first line\n  indented]\n'
        'B:[\n    first line\n      indented\n]',
      );
    });
  });

  group('U3a preview isolation and generation lifecycle', () {
    PromptPayload makeMutatingPayload({
      required Map<String, String> sessionVars,
      required Map<String, String> globalVars,
    }) {
      return PromptPayload(
        character: Character(
          id: 'char_1',
          name: 'Lyra',
          systemPrompt: 'Stay grounded as Lyra.',
          characterVersion: '3.2',
        ),
        persona: const Persona(id: 'p1', name: 'Alex', prompt: 'Traveler'),
        preset: const Preset(
          id: 'preset_1',
          name: 'Roleplay',
          blocks: [
            PresetBlock(
              id: 'main',
              name: 'System',
              role: 'system',
              content:
                  '{{.turn++}} {{setvar::mode::active}} {{\$runs++}} '
                  '{{#if .mode}}Mode={{.mode}}{{/if}} '
                  'Prompt={{charPrompt}} Last={{lastUserMessage}}',
            ),
            PresetBlock(
              id: 'chat_history',
              name: 'History',
              role: 'system',
              content: '',
            ),
          ],
        ),
        history: [
          ChatMessage(id: 'm1', role: 'user', content: 'Where is the bridge?'),
          ChatMessage(id: 'm2', role: 'assistant', content: 'North of town.'),
        ],
        apiConfig: ApiConfig(
          id: 'api_1',
          name: 'Test API',
          model: 'test-model',
          contextSize: 8192,
          maxTokens: 512,
        ),
        sessionVars: sessionVars,
        globalVars: globalVars,
      );
    }

    test('repeated previews do not corrupt or advance stored variables', () {
      final storedSessionVars = <String, String>{'turn': '5'};
      final storedGlobalVars = <String, String>{'runs': '10'};

      final preview1 = buildPrompt(
        makeMutatingPayload(
          sessionVars: storedSessionVars,
          globalVars: storedGlobalVars,
        ),
      );
      final preview2 = buildPrompt(
        makeMutatingPayload(
          sessionVars: storedSessionVars,
          globalVars: storedGlobalVars,
        ),
      );

      // Stored maps remain untouched across repeated previews.
      expect(storedSessionVars, {'turn': '5'});
      expect(storedGlobalVars, {'runs': '10'});

      // Both previews produce identical assembled prompts and pending deltas.
      expect(preview1.messages.first.content, preview2.messages.first.content);
      expect(
        preview1.messages.first.content,
        '6  11 Mode=active Prompt=Stay grounded as Lyra. Last=Where is the bridge?',
      );
      expect(preview1.sessionVars, {'turn': '6', 'mode': 'active'});
      expect(preview1.globalVars, {'runs': '11'});
      expect(preview2.sessionVars, {'turn': '6', 'mode': 'active'});
      expect(preview2.globalVars, {'runs': '11'});
    });

    test('aborted generation does not persist pending session vars', () {
      final baseSession = ChatSession(
        id: 'char_1_0',
        characterId: 'char_1',
        sessionIndex: 0,
        sessionVars: const {'turn': '5'},
      );
      final prompt = buildPrompt(
        makeMutatingPayload(
          sessionVars: baseSession.sessionVars,
          globalVars: const {'runs': '10'},
        ),
      );

      final aborted = const SavedMessageWriter().writeAssistant(
        text: 'Partial',
        reasoning: null,
        currentSession: baseSession,
        isAborted: () => true,
        pendingSessionVars: prompt.sessionVars,
        macroLimitHits: prompt.macroLimitHits,
      );

      expect(aborted.session?.sessionVars, {'turn': '5'});
      expect(aborted.session?.messages, isEmpty);
    });

    test('continuation merges macroLimitHits from original and continuation prompts', () {
      final session = ChatSession(
        id: 'char_1_0',
        characterId: 'char_1',
        sessionIndex: 0,
      );
      final initialState = const SavedMessageWriter().writeAssistant(
        text: 'Part one.',
        reasoning: null,
        currentSession: session,
        isAborted: () => false,
        macroLimitHits: const ['space'],
      );
      final original = initialState.session!.messages.single;
      final contState = const SavedMessageWriter().writeAssistant(
        text: 'Part two.',
        reasoning: null,
        currentSession: initialState.session!,
        isAborted: () => false,
        macroLimitHits: const ['roll', 'space'],
      );
      final generated = contState.session!.messages.last;

      final merged = mergeContinuationMessage(original, generated);

      expect(macroLimitHitsOf(merged), ['space', 'roll']);
      expect(
        ChatMessageMapper.toMap(
          merged,
          const ChatMessageMapperContext(isGenerating: false),
        )['macroLimitHit'],
        isTrue,
      );
    });
  });

  group('U3a preset, lorebook, regex, and U1b memory compatibility', () {
    test('sanitized roleplay preset renders with lorebooks, Unicode regex, and U1b memory fit', () {
      final history = [
        ChatMessage(
          id: 'm1',
          role: 'user',
          content: 'We crossed the ancient stone bridge at dusk.',
        ),
        ChatMessage(
          id: 'm2',
          role: 'assistant',
          content: 'Lanterns flickered along the river.',
        ),
      ];
      final memoryEntry = MemoryEntry(
        id: 'mem_1',
        title: 'Bridge Crossing',
        keys: const ['bridge'],
        content: 'They crossed the stone bridge at dusk.',
        messageIds: const ['m1', 'm2'],
      );
      final memorySelection = MemorySelector.select(
        MemorySelectionInput(
          entries: [memoryEntry],
          keywordMatchedTerms: const {'mem_1': ['bridge']},
          maxInjectionTokens: 1000,
          maxInjectedEntries: 1,
          vectorWeight: 0,
          recencyBoost: false,
          importanceBoost: false,
          diversityAware: false,
        ),
      );

      final lorebook = Lorebook(
        id: 'lb_1',
        name: 'World',
        entries: [
          LorebookEntry(
            id: 'le_1',
            comment: 'Stone Bridge',
            keys: const ['bridge'],
            content: 'Bridge status: {{.bridge_state ||= intact}}',
          ),
        ],
      );

      final preset = Preset(
        id: 'rp_1',
        name: 'Sanitized RP Preset',
        blocks: const [
          PresetBlock(
            id: 'main',
            name: 'Main',
            role: 'system',
            content:
                '{{setvar::tone::vivid}}'
                '{{if .tone}}\n'
                '  Tone: {{.tone}}\n'
                '  Model: {{model}} ({{maxPrompt}})\n'
                '{{/if}}\n'
                '{{#if charVersion}}Card v{{charVersion}}{{/if}}',
          ),
          PresetBlock(
            id: 'world_info_before',
            name: 'Lore Before',
            role: 'system',
            content: '',
          ),
          PresetBlock(
            id: 'chat_history',
            name: 'History',
            role: 'system',
            content: '',
          ),
          PresetBlock(
            id: 'post_note',
            name: 'Post',
            role: 'system',
            content: 'Latest user: {{lastUserMessage}}',
          ),
        ],
        regexes: const [
          PresetRegex(
            id: 'rx_unicode',
            name: 'Normalize word',
            regex: r'/\p{L}+/u',
            replacement: r'$&',
            placement: [2],
          ),
        ],
      );

      final result = buildPrompt(
        PromptPayload(
          character: Character(
            id: 'char_rp',
            name: 'Elowen',
            characterVersion: '2.4',
          ),
          preset: preset,
          history: history,
          lorebooks: [lorebook],
          apiConfig: ApiConfig(
            id: 'api_rp',
            name: 'RP API',
            model: 'rp-large',
            contextSize: 4096,
            maxTokens: 596,
          ),
          memorySelection: memorySelection,
          memoryInjectionTarget: 'hard_block',
        ),
      );

      // U1b invariant: memory covering already-visible turns is omitted.
      expect(result.breakdown.visibleMessageIds, {'m1', 'm2'});
      expect(result.messages.where((m) => m.blockId == 'memory'), isEmpty);

      // Preset macros, conditional whitespace, model macros, and lorebook macros resolve.
      final systemContents = result.messages
          .where((m) => m.role == 'system')
          .map((m) => m.content)
          .join('\n---\n');
      expect(systemContents, contains('Tone: vivid\nModel: rp-large (3500)'));
      expect(systemContents, contains('Card v2.4'));
      expect(systemContents, contains('Bridge status: intact'));
      expect(
        systemContents,
        contains('Latest user: We crossed the ancient stone bridge at dusk.'),
      );

      // Inspector token breakdown and provider message token counts are positive and valid.
      final apiMessages = buildApiMessages(result.messages);
      expect(countRequestTokens(apiMessages), greaterThan(0));
      expect(result.breakdown.totalTokens, greaterThanOrEqualTo(countRequestTokens(apiMessages)));
      expect(result.macroLimitHits, isEmpty);
    });

    test('buildPrompt collects macroLimitHits when a preset exceeds caps', () {
      final result = buildPrompt(
        PromptPayload(
          character: Character(id: 'c1', name: 'Alice'),
          preset: const Preset(
            id: 'p1',
            name: 'Capped',
            blocks: [
              PresetBlock(
                id: 'main',
                name: 'Main',
                role: 'system',
                content: 'x{{space::5000}}y{{roll::5000d6}}z',
              ),
              PresetBlock(
                id: 'chat_history',
                name: 'History',
                role: 'system',
                content: '',
              ),
            ],
          ),
          history: const [],
          apiConfig: ApiConfig(
            id: 'api_capped',
            name: 'Capped API',
            contextSize: 4096,
            maxTokens: 256,
          ),
        ),
      );

      expect(result.macroLimitHits, containsAll(['space', 'roll']));
      expect(result.messages.first.content.length, MacroLimits.maxRepeat + 3);
    });
  });
}
