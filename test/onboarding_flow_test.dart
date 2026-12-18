import 'package:drift/native.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/models/api_config.dart';
import 'package:glaze_flutter/core/models/character.dart';
import 'package:glaze_flutter/core/services/onboarding_service.dart';
import 'package:glaze_flutter/core/state/character_provider.dart';
import 'package:glaze_flutter/core/state/db_provider.dart';
import 'package:glaze_flutter/features/onboarding/onboarding_screen.dart';
import 'package:glaze_flutter/features/settings/api_list_provider.dart';
import 'package:glaze_flutter/shared/shell/desktop/desktop_layout_provider.dart';
import 'package:glaze_flutter/shared/theme/app_theme.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/theme/theme_provider.dart';

void main() {
  Future<void> pumpPhoneOnboarding(
    WidgetTester tester, {
    required ProviderContainer container,
    bool lightTheme = false,
  }) async {
    SharedPreferences.setMockInitialValues({'onboarding_complete': false});
    await EasyLocalization.ensureInitialized();
    await tester.binding.setSurfaceSize(const Size(412, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const preset = ThemePreset(id: 'default', name: 'Default');

    await tester.runAsync(() async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: EasyLocalization(
            supportedLocales: const [Locale('en'), Locale('ru')],
            path: 'assets/translations',
            fallbackLocale: const Locale('en'),
            startLocale: const Locale('en'),
            child: Builder(
              builder: (context) => MaterialApp(
                debugShowCheckedModeBanner: false,
                localizationsDelegates: context.localizationDelegates,
                supportedLocales: context.supportedLocales,
                locale: context.locale,
                theme: lightTheme
                    ? AppTheme.light(preset)
                    : AppTheme.dark(preset),
                home: const DesktopScope(
                  isDesktop: false,
                  child: OnboardingScreen(),
                ),
              ),
            ),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      for (var i = 0; i < 4; i++) {
        await tester.pump(Duration.zero);
      }
      await tester.pump(const Duration(milliseconds: 400));
    });
  }

  Future<void> settleSlide(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets('Look step switches theme mode and accent color live', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await pumpPhoneOnboarding(tester, container: container, lightTheme: true);

    // Advance from Welcome -> Look.
    await tester.tap(find.text('Next'));
    await settleSlide(tester);
    expect(find.text('Make It Yours'), findsOneWidget);
    expect(
      find.text('Ready when you are. How should we begin?'),
      findsOneWidget,
    );

    // Verify heading text uses light-theme dark ink, not hardcoded white.
    final titleText = tester.widget<Text>(find.text('Make It Yours'));
    expect(titleText.style?.color, isNot(Colors.white));

    // Switch mode to Light (default preset starts dark) and pick an accent.
    await tester.tap(find.text('Light'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await settleSlide(tester);
    expect(container.read(themeProvider).effectiveThemeMode, kThemeModeLight);

    await tester.ensureVisible(find.bySemanticsLabel('#007AFF'));
    await tester.tap(find.bySemanticsLabel('#007AFF'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      container.read(themeProvider).activePreset.accent,
      const Color(0xFF007AFF),
    );
  });

  testWidgets(
    'API step reflects connection status and Character step reflects count',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [
          appDbProvider.overrideWithValue(db),
          activeApiConfigProvider.overrideWithValue(
            const ApiConfig(
              id: 'cfg-1',
              name: 'OpenRouter',
              endpoint: 'https://openrouter.ai/api/v1',
              model: 'deepseek/deepseek-chat',
            ),
          ),
          charactersProvider.overrideWith(
            () => _StaticCharactersNotifier([
              const Character(id: 'char-1', name: 'Aria'),
            ]),
          ),
        ],
      );
      addTearDown(container.dispose);

      await pumpPhoneOnboarding(tester, container: container);

      // Welcome -> Look -> Connect API.
      await tester.tap(find.text('Next'));
      await settleSlide(tester);
      await tester.tap(find.text('Next'));
      await settleSlide(tester);

      expect(find.text('Connect an AI'), findsOneWidget);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('OpenRouter'), findsOneWidget);
      // Connected state offers Next instead of Skip for now.
      expect(find.text('Next'), findsOneWidget);

      // Connect API -> Import Characters.
      await tester.tap(find.text('Next'));
      await settleSlide(tester);

      expect(find.text('Import Characters'), findsOneWidget);
      expect(find.text('Ready: 1'), findsOneWidget);
      expect(find.text('Explore Our Picks'), findsNothing);
      expect(find.text('Import Character File'), findsOneWidget);
      expect(find.text('Browse Online Catalogs'), findsOneWidget);
    },
  );

  testWidgets('finishing onboarding marks onboarding_complete true', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        appDbProvider.overrideWithValue(db),
        activeApiConfigProvider.overrideWithValue(null),
        charactersProvider.overrideWith(() => _StaticCharactersNotifier([])),
      ],
    );
    addTearDown(container.dispose);

    await pumpPhoneOnboarding(tester, container: container);

    // Welcome -> Look -> API -> Character -> All Set.
    await tester.tap(find.text('Next'));
    await settleSlide(tester);
    await tester.tap(find.text('Next'));
    await settleSlide(tester);
    await tester.tap(find.text('Skip for now'));
    await settleSlide(tester);
    await tester.tap(find.text('Skip for now'));
    await settleSlide(tester);

    expect(find.text("You're All Set"), findsOneWidget);
    expect(find.text('Go to Characters'), findsOneWidget);

    // Review an unfinished step without marking setup complete.
    await tester.tap(find.text('Connect an AI'));
    await settleSlide(tester);
    expect(find.text('Skip for now'), findsOneWidget);
    expect(await isOnboardingComplete(), isFalse);
    await tester.tap(find.text('Skip for now'));
    await settleSlide(tester);
    await tester.tap(find.text('Skip for now'));
    await settleSlide(tester);
    await tester.tap(find.text('Go to Characters'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(await isOnboardingComplete(), isTrue);
  });
}

class _StaticCharactersNotifier extends CharactersNotifier {
  final List<Character> _items;
  _StaticCharactersNotifier(this._items);

  @override
  Future<List<Character>> build() async => _items;
}
