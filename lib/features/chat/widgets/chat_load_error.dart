import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/glaze_action_button.dart';

/// Stands in for the messages of a chat that could not be loaded.
class ChatLoadError extends StatelessWidget {
  const ChatLoadError({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 42,
            color: context.cs.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            '${'title_error'.tr()}: $error',
            textAlign: TextAlign.center,
            maxLines: 8,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          GlazeActionButton(
            icon: Icons.refresh_rounded,
            label: 'btn_retry'.tr(),
            tone: GlazeActionTone.primary,
            onTap: onRetry,
          ),
        ],
      ),
    ),
  );
}
