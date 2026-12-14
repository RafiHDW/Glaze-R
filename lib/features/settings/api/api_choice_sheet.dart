import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/glaze_bottom_sheet.dart';

typedef ApiChoice = ({String value, String label, String? hint});

/// A sheet that picks one of a few fixed values; the current one is checked.
Future<void> showApiChoiceSheet(
  BuildContext context, {
  required String title,
  required List<ApiChoice> choices,
  required String? current,
  required ValueChanged<String> onPicked,
}) => GlazeBottomSheet.show<void>(
  context,
  title: title,
  items: [
    for (final choice in choices)
      BottomSheetItem(
        label: choice.label,
        hint: choice.hint,
        icon: choice.value == current ? Icons.check : null,
        iconColor: context.cs.primary,
        onTap: () {
          Navigator.of(context, rootNavigator: true).pop();
          onPicked(choice.value);
        },
      ),
  ],
);
