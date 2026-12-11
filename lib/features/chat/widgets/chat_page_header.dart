import 'package:flutter/material.dart';

import '../../../shared/theme/surface_colors.dart';
import '../../../shared/widgets/glass_surface.dart';
import '../../../shared/widgets/glaze_scaffold.dart';
import 'chat_blur_region_tracker.dart';

class ChatPageHeader extends StatelessWidget {
  const ChatPageHeader({
    super.key,
    required this.desktop,
    required this.hidden,
    required this.blurViaWebView,
    required this.onBack,
    required this.title,
    required this.actions,
  });

  final bool desktop;
  final bool hidden;
  final bool blurViaWebView;
  final VoidCallback onBack;
  final Widget title;
  final List<Widget> actions;

  Widget _pill(String id, {VoidCallback? onTap, required Widget child}) {
    const radius = 20.0;
    final surface = GlassSurface(
      borderRadius: BorderRadius.circular(radius),
      style: GlassSurfaceStyle.pill,
      onTap: onTap,
      child: child,
    );
    return blurViaWebView && !hidden
        ? BlurRegionTracker(id: id, radius: radius, child: surface)
        : surface;
  }

  @override
  Widget build(BuildContext context) {
    final back = Tooltip(
      message: MaterialLocalizations.of(context).backButtonTooltip,
      child: desktop
          ? IconButton(onPressed: onBack, icon: const Icon(Icons.arrow_back))
          : _pill(
              'chat-back',
              onTap: onBack,
              child: const SizedBox.square(
                dimension: 40,
                child: Icon(Icons.arrow_back_ios_new_rounded, size: 16),
              ),
            ),
    );
    final row = Row(
      children: [
        Expanded(child: title),
        ...actions,
      ],
    );
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : kGlazeHeaderHideDuration;

    return IgnorePointer(
      ignoring: hidden,
      child: ExcludeSemantics(
        excluding: hidden,
        child: ExcludeFocus(
          excluding: hidden,
          child: AnimatedSlide(
            offset: hidden ? const Offset(0, -1.5) : Offset.zero,
            duration: duration,
            curve: kGlazeHeaderHideCurve,
            child: AnimatedOpacity(
              opacity: hidden ? 0 : 1,
              duration: duration,
              curve: kGlazeHeaderHideCurve,
              child: SafeArea(
                bottom: false,
                child: desktop
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.surfaces.canvas,
                          border: Border(
                            bottom: BorderSide(
                              color: context.surfaces.hairlineBorder,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              back,
                              const SizedBox(width: 8),
                              Expanded(child: row),
                            ],
                          ),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Row(
                          children: [
                            back,
                            const SizedBox(width: 8),
                            Expanded(
                              child: _pill(
                                'chat-header',
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: 5,
                                  ),
                                  child: row,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
