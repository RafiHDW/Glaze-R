import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/catalog/widgets/catalog_onboarding_sheet.dart';
import 'package:glaze_flutter/features/character_list/widgets/character_hiding_onboarding_sheet.dart';
import 'package:glaze_flutter/features/onboarding/onboarding_screen.dart';
import 'package:glaze_flutter/features/onboarding/widgets/onboarding_desktop_wizard.dart';
import 'package:glaze_flutter/shared/shell/desktop/desktop_layout_provider.dart';
import 'package:glaze_flutter/shared/widgets/glaze_sheet.dart';
import 'package:glaze_flutter/shared/widgets/glaze_stepper_sheet.dart';

import 'helpers/pump_localized.dart';

/// Every one-time onboarding must present correctly when the window is wide
/// enough for the desktop layout — either its own wide build (the first-run
/// wizard) or the desktop window the sheet system substitutes for a bottom
/// sheet. These run at a desktop viewport so `isDesktopLayout` is true.
void main() {
  const desktop = Size(1280, 800);

  /// Pumps at a desktop viewport with a real (English) locale. [child] is
  /// built under the shell's [DesktopScope], so `showGlazeSheet` picks its
  /// window path and, inside the wizard, the wide build is selected.
  Future<void> pumpDesktop(
    WidgetTester tester,
    Widget child, {
    Map<String, Object> prefs = const {},
  }) async {
    await pumpLocalized(
      tester,
      DesktopScope(isDesktop: true, child: child),
      locale: const Locale('en'),
      prefs: prefs,
      surfaceSize: desktop,
    );
  }

  /// A frame or two for a pushed route's transition (180ms) to finish without
  /// `pumpAndSettle`, which would run forever against the guide tour's pulse.
  Future<void> settleRoute(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('first-run wizard', () {
    testWidgets('uses the wide wizard, not the phone flow', (tester) async {
      await pumpDesktop(tester, const OnboardingScreen());

      expect(find.byType(OnboardingDesktopWizard), findsOneWidget);
      expect(find.text('Welcome\nto Glaze'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('advances and goes back through the slides', (tester) async {
      await pumpDesktop(tester, const OnboardingScreen());

      await tester.tap(find.text('Next'));
      await settleRoute(tester);
      expect(find.text('Glaze Features'), findsOneWidget);

      // Back returns to the first slide.
      await tester.tap(find.byIcon(Icons.arrow_back).first);
      await settleRoute(tester);
      expect(find.text('Welcome\nto Glaze'), findsOneWidget);
    });

    testWidgets('lays out at the narrowest desktop window', (tester) async {
      // 768px is the desktop breakpoint; just past it is the tightest window
      // the wide wizard has to fit into.
      await pumpLocalized(
        tester,
        const DesktopScope(isDesktop: true, child: OnboardingScreen()),
        locale: const Locale('en'),
        surfaceSize: const Size(800, 600),
      );

      expect(find.byType(OnboardingDesktopWizard), findsOneWidget);
    });

    testWidgets('skip confirmation opens as a desktop window', (tester) async {
      await pumpDesktop(tester, const OnboardingScreen());

      await tester.tap(find.text('Skip Onboarding'));
      await settleRoute(tester);

      expect(find.text('Skip Onboarding?'), findsOneWidget);
      expect(find.byType(GlazeSheetWindow), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
    });
  });

  group('catalog explainer', () {
    testWidgets('opens as a desktop window and pages through', (tester) async {
      await pumpDesktop(
        tester,
        Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              key: const ValueKey('open'),
              onPressed: () => unawaited(showCatalogOnboarding(context)),
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open')));
      await settleRoute(tester);

      expect(find.byType(GlazeSheetWindow), findsOneWidget);
      expect(find.byType(GlazeStepperSheet), findsOneWidget);
      expect(find.text('Characters from across the web'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
    });
  });

  group('character-hiding explainer', () {
    testWidgets('opens chrome-less (no title bar / close button)', (
      tester,
    ) async {
      await pumpDesktop(
        tester,
        Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              key: const ValueKey('open'),
              onPressed: () =>
                  unawaited(maybeShowCharacterHidingOnboarding(context)),
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open')));
      await settleRoute(tester);

      expect(find.text('Character hidden'), findsOneWidget);
      final window = tester.widget<GlazeSheetWindow>(
        find.byType(GlazeSheetWindow),
      );
      expect(
        window.chrome,
        isFalse,
        reason: 'the explainer supplies its own chrome and dims the app behind '
            'it; a titled window would add a close button to a sheet that is '
            'deliberately non-dismissible for a few seconds',
      );
    });
  });
}
