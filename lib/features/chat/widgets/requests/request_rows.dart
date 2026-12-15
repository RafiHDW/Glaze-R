import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../state/request_timeline.dart';
import '../memory/memory_books_controls.dart';
import 'request_stage_label.dart';

/// A line of the Requests list: what it is, what it said, when it went out.
class _RequestRow extends StatelessWidget {
  const _RequestRow({
    required this.icon,
    required this.title,
    required this.meta,
    required this.onTap,
    this.preview,
    this.time,
    this.failed = false,
  });

  final IconData icon;
  final String title;
  final String meta;
  final String? preview;
  final String? time;
  final bool failed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return MemoryRow(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 20, color: cs.onSurfaceVariant),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The title wraps: the tail of a plugin or agent step name is
                // often what tells two rows apart.
                MemoryRowTitle(title),
                MemoryRowMeta(meta),
                if (failed)
                  MemoryRowState(
                    icon: Icons.error_outline_rounded,
                    label: 'requests_failed'.tr(),
                    problem: true,
                  ),
                if (preview case final preview?)
                  MemoryRowPreview(preview, maxLines: 1),
              ],
            ),
          ),
          if (time case final time?) ...[
            const SizedBox(width: 12),
            MemoryRowMeta(time),
          ],
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 22,
            color: cs.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// The request that has not been sent yet. There is exactly one.
class RequestPreviewRow extends StatelessWidget {
  const RequestPreviewRow({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _RequestRow(
    icon: Icons.visibility_outlined,
    title: 'requests_next_request'.tr(),
    meta: 'requests_next_request_desc'.tr(),
    onTap: onTap,
  );
}

/// One request already sent. Retries of one call share a row and are counted
/// on it.
class SentRequestRow extends StatelessWidget {
  const SentRequestRow({
    super.key,
    required this.group,
    required this.onOpen,
    this.replyPreview,
    this.turnNumber,
  });

  final RequestGroup group;
  final ValueChanged<RequestTimelineEntry> onOpen;

  /// First words of the reply this request led to, while that message is
  /// still in the session: it is what makes a row recognisable.
  final String? replyPreview;
  final int? turnNumber;

  @override
  Widget build(BuildContext context) {
    final entry = group.entries.single;
    final model = '${entry.capture.request['model'] ?? ''}';
    return _RequestRow(
      icon: requestFamilyIcon(entry.family),
      title: requestTitle(
        stage: entry.stage,
        agentId: entry.capture.row.agentId,
      ),
      meta: [
        if (turnNumber != null && group.kind == RequestGroupKind.turn)
          'requests_turn_numbered'.tr(args: ['$turnNumber']),
        if (model.isNotEmpty) model,
        if (entry.attempts > 1) 'requests_attempts_n'.plural(entry.attempts),
      ].join(' · '),
      preview: replyPreview,
      time: formatRequestTime(
        DateTime.fromMillisecondsSinceEpoch(group.startedAtMs),
      ),
      failed: entry.failed,
      onTap: () => onOpen(entry),
    );
  }
}
