import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/ui_scale.dart';
import '../models/installed_plugin.dart';

/// [plugin]'s picture in its package, or null when it has none.
String? pluginCoverPath(InstalledPlugin plugin) =>
    switch (plugin.manifest.icon) {
      final icon? => p.joinAll([plugin.directory, ...icon.split('/')]),
      null => null,
    };

/// A plugin's picture, or the extension glyph in its place.
class PluginCover extends StatelessWidget {
  const PluginCover({super.key, required this.plugin, required this.size});

  final InstalledPlugin plugin;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = pluginCoverPath(plugin);
    final glyph = Icon(
      Icons.extension_rounded,
      size: size * 0.5,
      color: context.cs.onSurfaceVariant,
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: context.glazeBorderRadius(size > 60 ? 12 : 10),
        child: ColoredBox(
          color: context.cs.surfaceContainerHighest,
          child: SizedBox.square(
            dimension: size,
            child: path == null
                ? glyph
                : Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                    errorBuilder: (_, _, _) => glyph,
                  ),
          ),
        ),
      ),
    );
  }
}
