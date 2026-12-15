import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';

/// The recessed box long, selectable text goes into: expanded message content,
/// a rendered lorebook entry. The one fill in the inspector, because the text
/// in it is the prompt's and not the app's.
class InspectorTextBox extends StatelessWidget {
  const InspectorTextBox({
    super.key,
    required this.child,
    this.maxHeight = 360,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final double maxHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: context.cs.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: SingleChildScrollView(child: child),
    );
  }
}

/// Prompt text inside an [InspectorTextBox].
TextStyle inspectorTextStyle(BuildContext context) =>
    TextStyle(fontSize: 13, height: 1.45, color: context.cs.onSurface);
