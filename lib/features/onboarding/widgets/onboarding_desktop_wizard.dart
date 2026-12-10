import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/ui_scale.dart';
import '../../../shared/widgets/glass_surface.dart';
import 'onboarding_chrome.dart';

/// Wide-window split onboarding card: a left visual pane and a right action
/// pane with the step title, description, interactive controls, and footer CTA.
class OnboardingDesktopWizard extends StatelessWidget {
  final int slideIndex;
  final int slideCount;
  final IconData icon;
  final String title;
  final String? description;
  final Widget? body;
  final Widget? visual;
  final String buttonLabel;
  final VoidCallback onNext;
  final VoidCallback? onBack;
  final VoidCallback? onSkip;

  const OnboardingDesktopWizard({
    super.key,
    required this.slideIndex,
    required this.slideCount,
    required this.icon,
    required this.title,
    required this.description,
    required this.body,
    this.visual,
    required this.buttonLabel,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });

  static const double _cardMaxWidth = 1040;
  static const double _cardMaxHeight = 760;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final cs = context.cs;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          width: size.width.clamp(0.0, _cardMaxWidth),
          height: (size.height - 40).clamp(0.0, _cardMaxHeight),
          child: GlassSurface(
            borderRadius: context.glazeBorderRadius(kGlazeSheetRadius),
            tint: cs.surface,
            border: Border.all(color: cs.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.10),
                blurRadius: 32,
                offset: const Offset(0, 12),
              ),
            ],
            child: Column(
              children: [
                _buildTopBar(),
                Expanded(child: _buildSlide(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      child: SizedBox(
        height: 42,
        child: Row(
          children: [
            SizedBox(
              width: 42,
              child: onBack == null
                  ? null
                  : OnboardingBackButton(onTap: onBack!),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: OnboardingStoriesBar(
                total: slideCount,
                current: slideIndex,
              ),
            ),
            if (onSkip != null) ...[
              const SizedBox(width: 16),
              OnboardingSkipButton(onTap: onSkip!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSlide(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 90, child: _buildVisual(context)),
          const SizedBox(width: 28),
          Expanded(flex: 115, child: _buildContent(context)),
        ],
      ),
    );
  }

  Widget _buildVisual(BuildContext context) {
    final cs = context.cs;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: context.glazeBorderRadius(kGlazeCardRadius),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: visual ?? OnboardingIconBubble(icon: icon)),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final cs = context.cs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 16, right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.tr(),
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                    height: 1.14,
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Text(
                      description!.tr(),
                      style: TextStyle(
                        fontSize: 15.5,
                        height: 1.55,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                if (body != null) ...[const SizedBox(height: 22), body!],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12, right: 8),
          child: OnboardingPrimaryButton(label: buttonLabel, onTap: onNext),
        ),
      ],
    );
  }
}
