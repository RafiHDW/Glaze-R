import 'dart:convert';

import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/db/repositories/chat_repo.dart';
import 'package:glaze_flutter/core/models/chat_message.dart';
import 'package:glaze_flutter/core/services/usage_stats_ledger.dart';
import 'package:glaze_flutter/core/state/db_provider.dart';
import 'package:glaze_flutter/features/chat/widgets/chat_stats_device_picker.dart';
import 'package:glaze_flutter/features/chat/widgets/chat_stats_sheet.dart';
import 'package:glaze_flutter/shared/utils/time_formatter.dart';

import 'helpers/pump_localized.dart';

const _phoneId = 'b-phone';
const _tabletId = 'c-tablet';
const _legacyId = 'd-legacy';

Map<String, Object> _prefs({bool others = true}) => {
  UsageStatsLedger.deviceIdKey: 'a-desktop',
  'chat_time_alice': 3600,
  UsageStatsLedger.modelUsageKey: jsonEncode({'model-own': 4}),
  if (others)
    UsageStatsLedger.otherDevicesKey: jsonEncode({
      _phoneId: {
        'name': 'Android',
        'chatTime': {'alice': 600, 'bob': 60},
        'modelUsage': {'model-own': 1, 'model-phone': 9},
      },
      _tabletId: {
        'name': 'Android',
        'chatTime': {'bob': 1200},
      },
      _legacyId: {
        'chatTime': {'bob': 5},
      },
    }),
};

/// Opens the General tab over a database with one chat of three messages.
Future<void> _open(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  bool others = true,
}) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.runAsync(
    () => ChatRepo(db).put(
      ChatSession(
        id: 'alice_0',
        characterId: 'alice',
        sessionIndex: 0,
        updatedAt: 1,
        messages: [
          for (var i = 0; i < 3; i++)
            ChatMessage(id: 'm$i', role: 'user', content: 'Hi', timestamp: i),
        ],
      ),
    ),
  );
  UsageStatsLedger.debugDeviceName = 'Windows · DESKTOP';
  addTearDown(() => UsageStatsLedger.debugDeviceName = null);
  await pumpLocalized(
    tester,
    const ChatStatsSheet(initialCharId: ''),
    locale: const Locale('en'),
    overrides: [appDbProvider.overrideWithValue(db)],
    prefs: _prefs(others: others),
    surfaceSize: size,
  );
  await _settle(tester);
  await tester.ensureVisible(find.text('stats_tab_general'.tr()));
  await _settle(tester);
  await tester.tap(find.text('stats_tab_general'.tr()));
  await _settle(tester);
  // The sheet refreshes the time every second.
  addTearDown(() => tester.pumpWidget(const SizedBox()));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    for (var j = 0; j < 4; j++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

Future<void> _pick(WidgetTester tester, String label) async {
  await tester.tap(find.byType(ChatStatsDevicePicker));
  await _settle(tester);
  await tester.tap(find.text(label).last);
  await _settle(tester);
}

/// Scrolls the figures so that Top Models, below them on a phone, is built.
Future<void> _scroll(WidgetTester tester, double dy) async {
  await tester.drag(find.byType(ListView).first, Offset(0, dy));
  await _settle(tester);
}

/// The counters animate digit by digit, so read what they were given.
Finder _figure(String value) => find.byWidgetPredicate(
  (w) =>
      w.runtimeType.toString() == 'RollingNumber' &&
      (w as dynamic).value == value,
);

void main() {
  for (final (layout, size) in [
    ('phone', const Size(390, 844)),
    ('desktop', const Size(1280, 900)),
  ]) {
    testWidgets('$layout: a device narrows time and models', (tester) async {
      await _open(tester, size: size);

      expect(find.text('Overall'), findsOneWidget);
      expect(_figure(formatDuration(5465)), findsOneWidget);
      expect(find.text('model-phone'), findsOneWidget);
      expect(_figure('5'), findsOneWidget, reason: 'model-own on both');

      await _pick(tester, 'Android 1');
      expect(_figure(formatDuration(660)), findsOneWidget);
      expect(find.text('model-phone'), findsOneWidget);
      expect(_figure('5'), findsNothing);
      // Messages carry no device: still all three, and the note says so.
      expect(_figure('3'), findsOneWidget);
      expect(find.textContaining('count every device'), findsOneWidget);

      await _pick(tester, 'Windows · DESKTOP');
      expect(_figure(formatDuration(3600)), findsOneWidget);
      expect(find.text('This device'), findsOneWidget);
      await _scroll(tester, -400);
      expect(find.text('model-own'), findsOneWidget);
      expect(find.text('model-phone'), findsNothing);
      await _scroll(tester, 400);

      await _pick(tester, 'Other device');
      expect(_figure(formatDuration(5)), findsOneWidget);
      expect(find.text('stats_models_empty'.tr()), findsOneWidget);

      await _pick(tester, 'Overall');
      expect(_figure(formatDuration(5465)), findsOneWidget);
      expect(find.textContaining('count every device'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a single device gets no picker', (tester) async {
    await _open(tester, others: false);
    expect(find.byType(ChatStatsDevicePicker), findsNothing);
    expect(_figure(formatDuration(3600)), findsOneWidget);
  });

  test('repeated names keep their number when the order changes', () {
    DeviceUsage device(String id, int seconds) => DeviceUsage(
      id: id,
      name: 'Android',
      isThisDevice: false,
      chatSeconds: seconds,
      modelUsage: const {},
    );
    final before = ChatStatsDevicePicker.displayNames([
      device('a', 9),
      device('b', 1),
    ]);
    final after = ChatStatsDevicePicker.displayNames([
      device('b', 20),
      device('a', 9),
    ]);
    expect(before, {'a': 'Android 1', 'b': 'Android 2'});
    expect(after, before);
  });
}
