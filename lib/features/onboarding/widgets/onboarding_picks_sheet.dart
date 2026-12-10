import 'package:flutter/material.dart';

import '../../../shared/shell/desktop/sidebar_sheet_provider.dart';
import '../../../shared/widgets/sheet_view.dart';
import '../../picks/widgets/picks_grid.dart';

/// Presents [PicksGrid] inside a [SheetView] during onboarding so a new user
/// can preview and import starter characters without leaving the setup flow.
class OnboardingPicksSheet extends StatefulWidget {
  const OnboardingPicksSheet({super.key});

  @override
  State<OnboardingPicksSheet> createState() => _OnboardingPicksSheetState();
}

class _OnboardingPicksSheetState extends State<OnboardingPicksSheet> {
  String _title = 'Our Picks';
  bool _canGoBack = false;
  VoidCallback? _folderBack;

  @override
  Widget build(BuildContext context) {
    return SheetView(
      title: _title,
      showBack: true,
      startExpanded: true,
      onBack: _canGoBack && _folderBack != null
          ? _folderBack
          : () => closeSheet(context),
      body: Builder(
        builder: (bodyContext) {
          final padding = MediaQuery.paddingOf(bodyContext);
          return PicksGrid(
            topPadding: padding.top + 8,
            bottomPadding: padding.bottom + 24,
            onFolderChanged: (title, _, canGoBack, onBack) {
              setState(() {
                _title = title;
                _canGoBack = canGoBack;
                _folderBack = onBack;
              });
            },
          );
        },
      ),
    );
  }
}
