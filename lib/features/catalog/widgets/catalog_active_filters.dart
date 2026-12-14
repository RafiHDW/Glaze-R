import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/ui_scale.dart';
import '../catalog_models.dart';
import '../catalog_provider.dart';
import '../services/chub_provider.dart';
import '../services/datacat/datacat_discovery.dart';
import '../services/janitor_provider.dart';

/// The adult and tag filters in use, each with a tap to drop it.
class CatalogActiveFilters extends StatelessWidget {
  final CatalogState state;
  final CatalogNotifier notifier;

  const CatalogActiveFilters({
    super.key,
    required this.state,
    required this.notifier,
  });

  static const _nsfw = 'NSFW';

  /// What the source calls its tags. Their ids mean nothing on screen.
  List<CatalogTag> get _knownTags => switch (state.activeProvider) {
    CatalogProvider.chub => getCachedChubTags(),
    CatalogProvider.datacat => getCachedDatacatTags(),
    _ => getCachedJanitorTags(),
  };

  List<String> get _names {
    final ids = state.filters.tagIds;
    return {
      if (state.filters.nsfw) _nsfw,
      ...state.filters.tagNames,
      if (ids.isNotEmpty)
        for (final tag in _knownTags)
          if (tag.id != null && ids.contains(tag.id)) tag.name,
    }.toList();
  }

  void _remove(String name) {
    final filters = state.filters;
    if (name == _nsfw) {
      notifier.setFilters(filters.copyWith(nsfw: false));
      return;
    }
    // A tag can be picked by id or typed by name; either way it has to go.
    final ids = {
      for (final tag in _knownTags)
        if (tag.name == name && tag.id != null) tag.id!,
    };
    notifier.setFilters(
      filters.copyWith(
        tagNames: [
          for (final n in filters.tagNames)
            if (n != name) n,
        ],
        tagIds: [
          for (final id in filters.tagIds)
            if (!ids.contains(id)) id,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final names = _names;
    if (names.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Row(
        children: [
          for (final name in names)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: _FilterChip(
                label: name,
                isAdult: name == _nsfw,
                onRemove: () => _remove(name),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isAdult;
  final VoidCallback onRemove;

  const _FilterChip({
    required this.label,
    required this.isAdult,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isAdult ? context.cs.error : context.cs.primary;
    final radius = context.glazeBorderRadius(16);
    return Semantics(
      button: true,
      label: '${MaterialLocalizations.of(context).deleteButtonTooltip} $label',
      excludeSemantics: true,
      child: Material(
        color: accent.withValues(alpha: 0.14),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: accent.withValues(alpha: 0.5)),
        ),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: radius,
          onTap: onRemove,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: context.cs.onSurface),
                ),
                const SizedBox(width: 6),
                Icon(Icons.close_rounded, size: 14, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
