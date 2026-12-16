import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/shared/theme/app_theme.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/utils/color_utils.dart';
import 'package:glaze_flutter/shared/widgets/nav_tab_button.dart';

import 'helpers/pump_glaze_app.dart';

/// The selected tab's icon sits on the primaryContainer pill and must stay
/// visible on every theme, including custom ones that never set that role.
void main() {
  setUpAll(initLocalizationOnce);

  Future<(Color icon, Color pill)> pumpActiveTab(
    WidgetTester tester,
    ThemeData theme,
  ) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          child: Builder(
            builder: (context) => MaterialApp(
              theme: theme,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              locale: context.locale,
              home: Scaffold(
                body: Center(
                  child: NavTabButton(
                    item: kNavTabItems.first,
                    isActive: true,
                    onTap: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    final icon = tester.widget<Icon>(find.byType(Icon)).color!;
    return (icon, theme.colorScheme.primaryContainer);
  }

  testWidgets('a custom theme keeps the active icon readable on its pill', (
    tester,
  ) async {
    final custom = ThemePreset.fromJson({
      'id': 'rcamber',
      'name': 'RC Amber',
      'themeMode': 'dark',
      'accentColor': '#FFB347',
    });
    final theme = AppTheme.dark(custom);
    // The case that hid the icon: the pill defaults to the accent itself.
    expect(theme.colorScheme.primaryContainer, theme.colorScheme.primary);
    final (icon, pill) = await pumpActiveTab(tester, theme);
    expect(contrastRatio(icon, pill), greaterThanOrEqualTo(3));
  });

  testWidgets('the default Glaze theme keeps its amber icon', (tester) async {
    final theme = AppTheme.dark(kGlazeDefault);
    final (icon, pill) = await pumpActiveTab(tester, theme);
    expect(icon, theme.colorScheme.primary);
    expect(contrastRatio(icon, pill), greaterThanOrEqualTo(3));
  });
}
