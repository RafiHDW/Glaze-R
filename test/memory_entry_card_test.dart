import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/models/memory_book.dart';
import 'package:glaze_flutter/features/chat/widgets/memory/memory_entry_card.dart';

import 'helpers/pump_localized.dart';

void main() {
  testWidgets('shows the Ledger range in an approved entry header', (
    tester,
  ) async {
    const range =
        '19.09.2026 · RP_Day 0 · 19:20 -> 19.09.2026 · RP_Day 0 · 19:35';
    // The row's subtitle counts messages with `.plural()`, which needs a
    // loaded locale — `.tr()`'s fall back to the raw key does not extend to it.
    await pumpLocalized(
      tester,
      MemoryEntryCard(
        entry: const MemoryEntry(
          id: 'entry-1',
          title: '1-15',
          content: 'Approved memory',
          ledgerRange: range,
        ),
        onEdit: () {},
        onDelete: () {},
      ),
    );

    expect(
      find.text('memory_messages_range'.tr(namedArgs: {'range': '1-15'})),
      findsOneWidget,
    );
    expect(find.textContaining(range), findsOneWidget);
  });
}
