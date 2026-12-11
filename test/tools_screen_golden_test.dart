import 'dart:io';

import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/models/persona.dart';
import 'package:glaze_flutter/core/models/preset.dart';
import 'package:glaze_flutter/core/navigation/router.dart';
import 'package:glaze_flutter/core/state/active_selection_provider.dart';
import 'package:glaze_flutter/core/state/db_provider.dart';
import 'package:glaze_flutter/features/presets/preset_list_provider.dart';

import 'helpers/pump_glaze_app.dart';
import 'helpers/test_container.dart';

/// Renders the Tools workspace on Android and Windows to PNG.
///
/// Run with:
///   GLAZE_GOLDENS=1 flutter test --update-goldens test/tools_screen_golden_test.dart
Future<ByteData> _font(String path) async =>
    ByteData.view(Uint8List.fromList(File(path).readAsBytesSync()).buffer);

Future<void> _loadFonts() async {
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      _font(
        '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/fl/flutter'}'
        '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ),
    );
  await icons.load();
  final loader = FontLoader('NeueMontreal')
    ..addFont(_font('assets/fonts/neue-montreal/NeueMontreal-Regular.otf'))
    ..addFont(_font('assets/fonts/neue-montreal/NeueMontreal-Medium.otf'))
    ..addFont(_font('assets/fonts/neue-montreal/NeueMontreal-Bold.otf'));
  await loader.load();
}

final bool _runGoldens = Platform.environment['GLAZE_GOLDENS'] == '1';

Future<AppDatabase> _seedDb(ProviderContainer container) async {
  await container
      .read(personaRepoProvider)
      .put(const Persona(id: 'p-demo', name: 'Alice'));
  await container
      .read(presetRepoProvider)
      .put(const Preset(id: 'pr-demo', name: 'Storyteller'));
  container.read(activePersonaIdProvider.notifier).state = 'p-demo';
  container.read(activePresetIdProvider.notifier).state = 'pr-demo';
  await container.read(presetListProvider.future);
  return container.read(appDbProvider);
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await _loadFonts();
  });

  Future<ProviderContainer> pumpTools(WidgetTester tester, Size size) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = makeContainer(db);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    await _seedDb(container);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpGlazeApp(
      tester,
      container: container,
      prefsSeed: {
        'hideBuildWatermark': true,
        'activePresetId': 'pr-demo',
        'activePersonaId': 'p-demo',
      },
    );
    await tester.runAsync(() async {
      container.read(activePresetIdProvider.notifier).state = 'pr-demo';
      await container.read(presetListProvider.future);
    });
    return container;
  }

  testWidgets('Tools workspace on Android', (tester) async {
    final container = await pumpTools(tester, const Size(412, 892));
    container.read(routerProvider).go('/tools');
    await pumpNavigation(tester);

    expect(container.read(activePresetIdProvider), 'pr-demo');
    expect(
      container
          .read(presetListProvider)
          .requireValue
          .map((preset) => preset.id),
      contains('pr-demo'),
    );
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Storyteller'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/tools_screen.png'),
    );
  }, skip: !_runGoldens);

  testWidgets(
    'Tools workspace on Windows',
    (tester) async {
      final container = await pumpTools(tester, const Size(1600, 900));
      container.read(routerProvider).go('/tools');
      await pumpNavigation(tester);

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/tools_screen_desktop.png'),
      );
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
    skip: !_runGoldens,
  );
}
