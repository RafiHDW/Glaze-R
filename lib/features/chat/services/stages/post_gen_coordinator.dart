import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/models/character.dart';
import '../../../../core/models/chat_message.dart';
import '../../../../core/llm/prompt/main_model_context_snapshot.dart';
import '../../../../core/services/generation_notification_service.dart';
import '../../chat_generation_service.dart';
import '../../chat_state.dart';
import 'auto_summary_stage.dart';
import 'ext_blocks_stage.dart';
import 'memory_draft_stage.dart';
import 'stage_context.dart';
import 'sync_notification_stage.dart';

/// Post-generation task scheduler.
///
/// Pipeline order:
///   1. Sync + notification (immediate, awaited)
///   2. Auto-summary (parallel fire-and-forget)
///   3. Auto-create memory drafts (parallel fire-and-forget)
///   4. Extension blocks (parallel fire-and-forget, agentSwipeId=-1)
class PostGenCoordinator {
  final StageContext ctx;
  final SyncNotificationStage syncStage;
  final MemoryDraftStage draftStage;
  final AutoSummaryStage autoSummaryStage;
  final ExtBlocksStage extBlocksStage;

  PostGenCoordinator(this.ctx)
    : syncStage = SyncNotificationStage(ctx),
      draftStage = MemoryDraftStage(ctx),
      autoSummaryStage = AutoSummaryStage(ctx),
      extBlocksStage = ExtBlocksStage(ctx);

  void _runInBackground(
    Future<void> Function() task,
    String label,
    GenerationNotificationService notifService, {
    void Function()? onTaskNotStarted,
  }) {
    unawaited(() async {
      var taskStarted = false;
      PostGenerationForegroundLease? lease;
      try {
        lease = await notifService.acquirePostGenerationLease();
        taskStarted = true;
        await task();
      } catch (error, stackTrace) {
        debugPrint(
          '[PostGenCoordinator] background $label failed: '
          '$error\n$stackTrace',
        );
      } finally {
        if (!taskStarted) onTaskNotStarted?.call();
        await lease?.release();
      }
    }());
  }

  void _launchExtensionBlocksInBackground({
    required ChatSession session,
    required Character? character,
    required MainModelContextSnapshot? mainModelContextSnapshot,
    required GenerationNotificationService notifService,
  }) {
    if (character == null) return;
    _runInBackground(
      () => extBlocksStage.launchForSwipe(
        session: session,
        character: character,
        agentSwipeId: -1,
        mainModelContextSnapshot: mainModelContextSnapshot,
      ),
      'extension blocks',
      notifService,
    );
  }

  Future<void> run({
    required ChatState result,
    required int genId,
    required Character? character,
    required ChatGenerationService service,
    required GenerationNotificationService notifService,
    required String completedMessageId,
    String? regenTargetId,
  }) async {
    if (!ctx.ref.mounted || !ctx.abortHandler.isCurrentGen(genId)) return;
    if (result.session == null) return;

    // Reserve the memory session before the first await so another memory
    // workflow cannot claim the same auto-generation batch while scheduling.
    final ordinaryMemoryLease = draftStage.reserveAutoGeneration(
      result.session,
    );

    // Stage 1: Sync + notification (immediate, awaited).
    try {
      await syncStage.run(
        result: result,
        genId: genId,
        character: character,
        notifService: notifService,
        completedMessageId: completedMessageId,
      );
    } catch (_) {
      ordinaryMemoryLease?.release();
      rethrow;
    }
    if (!ctx.ref.mounted || !ctx.abortHandler.isCurrentGen(genId)) {
      ordinaryMemoryLease?.release();
      return;
    }

    _runInBackground(
      () => autoSummaryStage.run(result.session),
      'auto-summary',
      notifService,
    );
    _runInBackground(
      () => draftStage.run(
        result.session,
        generationLease: ordinaryMemoryLease,
      ),
      'memory auto-draft',
      notifService,
      onTaskNotStarted: ordinaryMemoryLease?.release,
    );

    if (!ctx.ref.mounted || !ctx.abortHandler.isCurrentGen(genId)) return;

    // ExtBlocks are auxiliary and never own the send/Stop lifecycle.
    _launchExtensionBlocksInBackground(
      session: result.session!,
      character: character,
      mainModelContextSnapshot: result.mainModelContextSnapshot,
      notifService: notifService,
    );
  }
}
