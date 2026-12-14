import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/ui_scale.dart';

class DetailAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Drawn in the accent: an action that is already on.
  final bool active;

  const DetailAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });
}

/// The everyday actions of a profile, icon over label in equal columns.
class DetailActionRow extends StatelessWidget {
  final List<DetailAction> actions;

  const DetailActionRow({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final action in actions)
            Expanded(child: _buildAction(context, action)),
        ],
      ),
    );
  }

  Widget _buildAction(BuildContext context, DetailAction action) {
    final color = action.active
        ? context.cs.primary
        : context.cs.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: action.active ? true : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: context.glazeBorderRadius(kGlazeControlRadius),
          onTap: action.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Column(
              children: [
                Icon(action.icon, size: 22, color: color),
                const SizedBox(height: 6),
                Text(
                  action.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
