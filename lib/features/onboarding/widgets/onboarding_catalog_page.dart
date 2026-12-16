import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/shell/shell_header_pills.dart';
import '../../../shared/shell/shell_header_provider.dart';
import '../../../shared/theme/surface_colors.dart';
import '../../catalog/browse_screen.dart';
import '../../catalog/catalog_embed_scope.dart';

/// Pseudo-branch the embedded catalog publishes its header under. Negative and
/// distinct from [kDetachedChromeBranch] and the desktop window branches.
const int _kOnboardingCatalogBranch = -9001;

/// The Browse catalog opened on top of onboarding. Back (header or system)
/// returns to the onboarding step; imports stay here so the user can keep
/// browsing.
class OnboardingCatalogPage extends StatelessWidget {
  const OnboardingCatalogPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context, rootNavigator: true).push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 200),
          reverseTransitionDuration: const Duration(milliseconds: 200),
          pageBuilder: (_, _, _) => const OnboardingCatalogPage(),
          transitionsBuilder: (context, animation, _, child) =>
              MediaQuery.disableAnimationsOf(context)
              ? child
              : FadeTransition(opacity: animation, child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // A Material, not a bare ColoredBox: without one the header's text has no
    // DefaultTextStyle and Flutter draws its yellow "missing style" underline.
    return Material(
      color: context.surfaces.canvas,
      child: const CatalogEmbedScope(
        child: DetachedShellHost(
          hasChrome: true,
          headerBranch: _kOnboardingCatalogBranch,
          child: Stack(
            children: [
              Positioned.fill(child: BrowseScreen()),
              Positioned(top: 0, left: 0, right: 0, child: _Header()),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(
      shellHeaderProvider.select(
        (e) => resolveShellHeader(e, _kOnboardingCatalogBranch),
      ),
    );
    if (entry == null || entry.config.hidden) return const SizedBox.shrink();
    final config = entry.config;
    // The catalog only shows Back while searching; here Back always exists and
    // closes the page once the search is closed.
    final header = ShellHeaderConfig(
      title: config.title,
      titleWidget: config.titleWidget,
      onTitleTap: config.onTitleTap,
      actions: config.actions,
      showBack: true,
      onBack: config.onBack ?? () => Navigator.of(context).maybePop(),
      flat: config.flat,
      below: config.below,
    );
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, end: 4),
        child: ShellHeaderPills(config: header),
      ),
    );
  }
}
