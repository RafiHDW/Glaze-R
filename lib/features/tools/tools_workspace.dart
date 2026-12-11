import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/platform/haptics.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/surface_colors.dart';

class ToolsWorkspace extends StatelessWidget {
  const ToolsWorkspace({
    super.key,
    required this.inSidebar,
    required this.controller,
    required this.topPadding,
    required this.bottomPadding,
    required this.persona,
    required this.preset,
    required this.tools,
  });

  final bool inSidebar;
  final ScrollController controller;
  final double topPadding;
  final double bottomPadding;
  final ToolTile persona;
  final ToolTile preset;
  final List<ToolTile> tools;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = !inSidebar && constraints.maxWidth >= 680 ? 2 : 1;
        final summarySideBySide =
            !inSidebar &&
            constraints.maxWidth >= 390 &&
            MediaQuery.textScalerOf(context).scale(13) <= 19;
        final summary = summarySideBySide
            ? Row(
                children: [
                  Expanded(child: persona),
                  SizedBox(
                    height: 34,
                    child: VerticalDivider(
                      width: 1,
                      color: context.surfaces.quietHairlineBorder,
                    ),
                  ),
                  Expanded(child: preset),
                ],
              )
            : Column(
                children: [
                  persona,
                  Divider(
                    height: 1,
                    color: context.surfaces.quietHairlineBorder,
                  ),
                  preset,
                ],
              );

        return ListView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(
            inSidebar ? 10 : 16,
            topPadding + (inSidebar ? 0 : 10),
            inSidebar ? 10 : 16,
            bottomPadding,
          ),
          children: [
            if (!inSidebar)
              Text(
                'tools_workspace_eyebrow'.tr().toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: context.cs.onSurfaceVariant,
                ),
              ),
            Semantics(
              header: true,
              child: Text(
                'tab_tools'.tr(),
                style: TextStyle(
                  fontSize: inSidebar ? 20 : 36,
                  fontWeight: FontWeight.w700,
                  letterSpacing: inSidebar ? -0.6 : -1.08,
                ),
              ),
            ),
            SizedBox(height: inSidebar ? 8 : 16),
            _ToolSurface(child: summary),
            const SizedBox(height: 14),
            for (var i = 0; i < tools.length; i += columns)
              Padding(
                padding: EdgeInsets.only(bottom: inSidebar ? 4 : 8),
                child: columns == 1
                    ? _entry(tools[i])
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _entry(tools[i])),
                          const SizedBox(width: 8),
                          Expanded(
                            child: i + 1 < tools.length
                                ? _entry(tools[i + 1])
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
              ),
          ],
        );
      },
    );
  }

  Widget _entry(ToolTile tile) => inSidebar ? tile : _ToolSurface(child: tile);
}

class ToolTile extends StatelessWidget {
  const ToolTile({
    super.key,
    required this.icon,
    this.iconWidget,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Widget? iconWidget;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        onTap: () {
          Haptics.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                height: 34,
                width: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.cs.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: iconWidget == null
                    ? Icon(icon, size: 18, color: context.cs.primary)
                    : SizedBox.square(dimension: 30, child: iconWidget),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 17,
                color: context.cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolSurface extends StatelessWidget {
  const _ToolSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.surfaces;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.hairlineBorder),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              colors.specularHighlight.withValues(alpha: 0.09),
              colors.elevatedSurface,
            ),
            colors.elevatedSurface,
          ],
          stops: const [0, 0.48],
        ),
      ),
      child: child,
    );
  }
}
