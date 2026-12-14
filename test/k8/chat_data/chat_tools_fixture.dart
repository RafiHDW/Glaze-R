import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/db/repositories/llm_request_capture_repo.dart';
import 'package:glaze_flutter/core/llm/history_trim.dart';
import 'package:glaze_flutter/core/llm/transport/llm_call_event.dart';
import 'package:glaze_flutter/core/llm/transport/llm_capture_context.dart';
import 'package:glaze_flutter/core/models/agent_operation_record.dart';
import 'package:glaze_flutter/core/models/api_config.dart';
import 'package:glaze_flutter/core/models/character.dart';
import 'package:glaze_flutter/core/models/chat_message.dart';
import 'package:glaze_flutter/core/state/db_provider.dart';
import 'package:glaze_flutter/features/chat/chat_session_service.dart';
import 'package:glaze_flutter/features/settings/api_list_provider.dart';

import 'memory_fixture.dart';

const toolsApi = ApiConfig(
  id: 'api',
  name: 'Local model',
  model: 'plain-small',
  endpoint: 'http://127.0.0.1:1/v1',
  contextSize: 8000,
  historyTrimMode: HistoryTrimMode.stepped,
);

/// The memory fixture's chat with a card, a connection, and requests that
/// went out: one answered, one retried, one failed, one background job.
class ToolsFixture {
  ToolsFixture(this.base);

  final MemoryFixture base;

  List<Override> get overrides => [
    ...base.overrides,
    activeApiConfigProvider.overrideWithValue(toolsApi),
  ];

  static Future<ToolsFixture> seed() async {
    final base = await MemoryFixture.seed();
    final fx = ToolsFixture(base);
    final c = ProviderContainer(overrides: base.overrides);
    await c
        .read(characterRepoProvider)
        .put(
          const Character(
            id: memCharId,
            name: 'Mira',
            description:
                'A courier who walks the northern pass. She counts steps when '
                'she is afraid and never admits it.',
            personality: 'Dry, careful, loyal once.',
            scenario: 'The pass, two days before the snow.',
          ),
        );
    for (final (index, name) in [(1, 'The other road'), (2, '')]) {
      await c
          .read(chatRepoProvider)
          .put(
            ChatSession(
              id: 'session-mira-$index',
              characterId: memCharId,
              sessionIndex: index,
              sessionVars: {if (name.isNotEmpty) 'sessionName': name},
              messages: MemoryFixture.messages.take(6 * index).toList(),
            ),
          );
    }
    c.dispose();
    ChatSessionService.clearCache();
    return fx;
  }

  Future<void> setMessages(List<ChatMessage> messages) async {
    final c = ProviderContainer(overrides: base.overrides);
    final repo = c.read(chatRepoProvider);
    final session = await repo.getById(memSessionId);
    await repo.put(session!.copyWith(messages: messages));
    c.dispose();
  }

  Future<List<ChatMessage>> messages() async {
    final c = ProviderContainer(overrides: base.overrides);
    try {
      return (await c.read(chatRepoProvider).getById(memSessionId))!.messages;
    } finally {
      c.dispose();
    }
  }

  Future<void> addCapture({
    required int at,
    required String stage,
    String? messageId,
    String callId = 'call',
    int attempt = 1,
    String? reply,
    String? error,
    bool truncated = false,
  }) async {
    final db = base.db;
    await db
        .into(db.llmRequestCaptureRows)
        .insert(
          LlmRequestCaptureRowsCompanion.insert(
            sequence: at,
            createdAtMs: at,
            sessionId: const Value(memSessionId),
            stage: Value(stage),
            messageId: Value(messageId),
            pipelineRunId: const Value('run'),
            callId: Value('$stage-$at'),
            attempt: Value(attempt),
            protocol: const Value('openai'),
            truncated: truncated,
            eventJson: jsonEncode({
              'model': 'plain-small',
              'maxTokens': 1500,
              'temperature': 0.8,
              'stream': true,
              'protocolEndpoint': 'http://127.0.0.1:1/v1/chat/completions',
              'messages': [
                {
                  'role': 'system',
                  'content': 'You are Mira. Answer in the past tense.',
                },
                {'role': 'user', 'content': 'We should leave before dawn.'},
                {
                  'role': 'assistant',
                  'content': 'Mira tightened the strap and said nothing.',
                },
              ],
            }),
          ),
        );
    if (reply == null && error == null) return;
    await LlmRequestCaptureRepo(db).recordCallEvent(
      LlmCallEvent.transport(
        context: LlmCaptureContext(
          stage: stage,
          sessionId: memSessionId,
          pipelineRunId: 'run',
          callId: '$stage-$at',
        ),
        attempt: AgentOperationAttempt(
          attempt: attempt,
          statusCode: error == null ? 200 : 503,
          status: error == null ? 'ok' : 'error',
          startedAtMs: at,
          elapsedMs: 2,
          error: error,
        ),
        responseText: reply,
      ),
    );
  }
}

Future<ToolsFixture> seedTools(
  WidgetTester tester, {
  bool requests = true,
}) async {
  final fx = (await tester.runAsync(() async {
    final fx = await ToolsFixture.seed();
    if (requests) {
      final now = DateTime.now().millisecondsSinceEpoch;
      await fx.addCapture(
        at: now - 90000,
        stage: 'main',
        messageId: 'm58',
        reply: 'The ferry was late.',
      );
      await fx.addCapture(
        at: now - 60000,
        stage: 'summary',
        error: 'HTTP 503: the server is busy',
      );
      await fx.addCapture(
        at: now - 30000,
        stage: 'main',
        messageId: 'm60',
        reply: 'Mira looked at the water and did not step forward.',
      );
    }
    return fx;
  }))!;
  addTearDown(fx.base.db.close);
  return fx;
}
