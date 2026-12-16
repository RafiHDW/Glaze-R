import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/glaze_action_button.dart';
import '../memory/memory_books_controls.dart';

/// What you are looking at inside the inspector, and what you can do with it.
///
/// It carries no back button: the sheet's own header has one, and that one
/// closes the open request before it closes the sheet.
class InspectorToolbar extends StatelessWidget {
  const InspectorToolbar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: context.cs.onSurface,
                  ),
                ),
                MemoryRowMeta(subtitle ?? ''),
              ],
            ),
          ),
        ),
        for (final action in actions) ...[const SizedBox(width: 8), action],
      ],
    ),
  );
}

/// Switches between the readable request and the JSON that goes over the wire.
/// One button whose name says where it leads.
class InspectorViewToggle extends StatelessWidget {
  const InspectorViewToggle({
    super.key,
    required this.isRaw,
    required this.onChanged,
  });

  final bool isRaw;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => GlazeActionButton.iconOnly(
    icon: isRaw ? Icons.notes_rounded : Icons.data_object_rounded,
    label: isRaw ? 'requests_view_readable'.tr() : 'requests_view_raw'.tr(),
    onTap: () => onChanged(!isRaw),
  );
}
