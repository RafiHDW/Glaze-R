import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/models/character.dart';
import 'package:glaze_flutter/core/models/chat_message.dart';
import 'package:glaze_flutter/core/models/memory_book.dart';
import 'package:glaze_flutter/core/models/memory_graph.dart';
import 'package:glaze_flutter/core/models/summary_block.dart';
import 'package:glaze_flutter/core/state/db_provider.dart';
import 'package:glaze_flutter/core/state/summary_providers.dart';
import 'package:glaze_flutter/features/chat/chat_session_service.dart';

const memCharId = 'char-mira';
const memSessionId = 'session-mira';

/// A long chat whose summary and memory books hold every state the screens
/// have to show. Invented text, an in-memory database.
class MemoryFixture {
  MemoryFixture._(this.db);

  final AppDatabase db;

  late final overrides = [appDbProvider.overrideWithValue(db)];

  static final messages = [
    for (var i = 1; i <= 60; i++)
      ChatMessage(
        id: 'm$i',
        role: i.isOdd ? 'user' : 'assistant',
        content: 'Line $i of the walk over the pass.',
        timestamp: i,
      ),
  ];

  static SummaryBlock block(
    String id,
    int from,
    int to, {
    int level = 1,
    bool archived = false,
    List<String> childIds = const [],
    String content =
        'Mira crosses the pass with the guild courier. The bridge is out, so '
        'they wait for the ferry and trade stories. She learns the letter was '
        'opened before it reached her.',
    int tokens = 210,
    SummaryDraft? draft,
    bool stale = false,
  }) {
    final ids = [for (var i = from; i <= to; i++) 'm$i'];
    return SummaryBlock(
      id: id,
      level: level,
      content: content,
      messageIds: ids,
      sourceHash: stale
          ? 'old'
          : SummaryChain.fingerprint(ids, SummaryChain.index(messages)),
      childIds: childIds,
      archived: archived,
      tokens: tokens,
      sourceTokens: 2400,
      draft: draft,
    );
  }

  static final summary = [
    block('b1', 1, 20, level: 2, childIds: ['a1', 'a2']),
    block('a1', 1, 10, archived: true),
    block('a2', 11, 20, archived: true),
    block('b2', 21, 30),
    block('b3', 31, 40, stale: true),
    const SummaryBlock(
      id: 'n1',
      level: 0,
      content: 'Mira never says out loud that she is afraid of water.',
      tokens: 14,
    ),
  ];

  static MemoryEntry entry(
    String id,
    String title,
    String range, {
    String status = 'active',
    int createdAt = 1,
  }) => MemoryEntry(
    id: id,
    title: title,
    content:
        'The courier hid the second letter in the lining of the coat and asked '
        'Mira to carry it past the gate.',
    keys: const ['courier', 'letter', 'gate'],
    ledgerRange: range,
    messageIds: const ['m1', 'm2', 'm3'],
    status: status,
    createdAt: createdAt,
  );

  static MemoryDraft draft(
    String id,
    String title,
    String range, {
    String status = 'pending_approval',
    String content =
        'At the ferry Mira admits she read the first letter weeks ago.',
    String? error,
  }) => MemoryDraft(
    id: id,
    title: title,
    content: content,
    ledgerRange: range,
    messageIds: const ['m1', 'm2'],
    status: status,
    error: error,
    createdAt: 1,
  );

  static final entries = [
    entry('e1', 'The letter in the lining', 'Day 3 · 19:20', createdAt: 4),
    entry('e2', 'A debt to the guild', 'Day 4', createdAt: 3),
    entry(
      'e3',
      'What the ferryman saw',
      '',
      status: 'needs_rebuild',
      createdAt: 2,
    ),
  ];

  static final drafts = [
    draft('d1', '34-41', 'Day 6 · 08:10'),
    draft('d2', '42-50', '', status: 'pending_generation', content: ''),
    draft(
      'd3',
      'The broken bridge',
      '',
      status: 'needs_regeneration',
      content: '',
      error: 'The model returned an empty answer.',
    ),
  ];

  static Future<MemoryFixture> seed({
    List<SummaryBlock>? blocks,
    List<MemoryEntry>? memories,
    List<MemoryDraft>? pending,
  }) async {
    SharedPreferences.setMockInitialValues({});
    ChatSessionService.clearCache();
    final fx = MemoryFixture._(AppDatabase.forTesting(NativeDatabase.memory()));
    final c = ProviderContainer(overrides: fx.overrides);
    await c
        .read(characterRepoProvider)
        .put(Character(id: memCharId, name: 'Mira'));
    await c
        .read(chatRepoProvider)
        .put(
          ChatSession(
            id: memSessionId,
            characterId: memCharId,
            sessionIndex: 0,
            messages: messages,
          ),
        );
    final chain = blocks ?? summary;
    if (chain.isNotEmpty) {
      await c
          .read(summaryServiceProvider)
          .saveBlocks(
            sessionId: memSessionId,
            blocks: chain,
            messages: messages,
          );
    }
    final repo = c.read(memoryBookRepoProvider);
    final book = await repo.ensureForSession(memSessionId);
    await repo.put(
      book.copyWith(
        entries: memories ?? entries,
        pendingDrafts: pending ?? drafts,
      ),
    );
    c.dispose();
    ChatSessionService.clearCache();
    return fx;
  }

  Future<void> seedNames() async {
    final c = ProviderContainer(overrides: overrides);
    final repo = c.read(memoryEntityRepoProvider);
    for (final (id, name, type, count) in [
      ('n1', 'Mira', 'character', 12),
      ('n2', 'The courier', 'character', 5),
      ('n3', 'The ferry', 'place', 1),
    ]) {
      await repo.upsert(
        MemoryEntity(
          id: id,
          chatSessionId: memSessionId,
          memoryEntryId: 'e1',
          name: name,
          entityType: type,
          aliases: id == 'n2' ? const ['Tam', 'the boy'] : const [],
          mentionCount: count,
        ),
      );
    }
    c.dispose();
  }

  Future<MemoryBook> book() async {
    final c = ProviderContainer(overrides: overrides);
    try {
      return await c
          .read(memoryBookRepoProvider)
          .ensureForSession(memSessionId);
    } finally {
      c.dispose();
    }
  }

  Future<List<SummaryBlock>> chain() async {
    final c = ProviderContainer(overrides: overrides);
    try {
      return await c.read(summaryServiceProvider).getBlocks(memSessionId);
    } finally {
      c.dispose();
    }
  }
}

/// Seeds inside real time and closes the database with the test.
Future<MemoryFixture> seedMemory(
  WidgetTester tester, {
  List<SummaryBlock>? blocks,
  List<MemoryEntry>? memories,
  List<MemoryDraft>? pending,
}) async {
  final fx = (await tester.runAsync(
    () => MemoryFixture.seed(
      blocks: blocks,
      memories: memories,
      pending: pending,
    ),
  ))!;
  addTearDown(fx.db.close);
  return fx;
}

Widget sheetHost(Widget child) => Scaffold(body: child);
