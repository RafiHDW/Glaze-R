import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/navigation/router.dart';
import 'package:glaze_flutter/core/services/character_bulk_import_service.dart';
import 'package:glaze_flutter/core/state/db_provider.dart';
import 'package:glaze_flutter/features/character_list/character_import_persistence_provider.dart';
import 'package:glaze_flutter/features/character_list/character_list_screen.dart';
import 'package:glaze_flutter/shared/shell/desktop/desktop_file_drop.dart';
import 'package:go_router/go_router.dart';

import 'helpers/pump_glaze_app.dart';

void main() {
  setUpAll(initLocalizationOnce);

  testWidgets('a chat drop reaches the importer on the first visit', (
    tester,
  ) async {
    final importer = _RecordingImporter();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final router = GoRouter(
      initialLocation: '/chat/c1',
      routes: [
        ShellRoute(
          builder: (_, _, child) => DesktopFileDrop(child: child),
          routes: [
            GoRoute(
              path: '/chat/:id',
              builder: (_, _) => const Scaffold(body: Text('Chat')),
            ),
            GoRoute(
              path: '/characters',
              builder: (_, _) => const CharacterListScreen(),
            ),
          ],
        ),
      ],
    );
    final container = ProviderContainer(
      overrides: [
        appDbProvider.overrideWithValue(db),
        routerProvider.overrideWithValue(router),
        characterBulkImportServiceFactoryProvider.overrideWithValue(
          () async => importer,
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      router.dispose();
      await db.close();
    });
    await pumpGlazeApp(tester, container: container);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.byType(CharacterListScreen), findsNothing);

    void drop(String fileName) {
      final target = tester.widget<DropTarget>(find.byType(DropTarget));
      target.onDragDone!(
        DropDoneDetails(
          files: [
            DropItemFile(
              '${Directory.systemTemp.path}${Platform.pathSeparator}$fileName',
            ),
          ],
          localPosition: const Offset(10, 10),
          globalPosition: const Offset(10, 10),
        ),
      );
    }

    drop('from-chat.json');
    await pumpNavigation(tester);
    expect(find.byType(CharacterListScreen), findsOneWidget);
    expect(importer.importedNames, ['from-chat.json']);

    drop('from-characters.png');
    await pumpNavigation(tester);
    expect(importer.importedNames, ['from-chat.json', 'from-characters.png']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
  });
}

class _RecordingImporter extends Fake implements CharacterBulkImportService {
  final importedNames = <String>[];

  @override
  Future<CharacterBulkImportReport> run(
    List<CharacterImportSource> sources, {
    void Function(CharacterBulkImportProgress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    importedNames.addAll(sources.map((source) => source.name));
    return const CharacterBulkImportReport(imported: 0, failed: 0);
  }
}
