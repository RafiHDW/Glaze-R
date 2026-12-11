import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/preset.dart';
import '../../core/state/active_selection_provider.dart';
import '../../core/state/db_provider.dart';
import '../../shared/shell/desktop/desktop_floating_provider.dart';
import '../../shared/shell/desktop/desktop_layout_provider.dart';
import '../../shared/shell/desktop/sidebar_sheet_provider.dart';
import '../../shared/shell/desktop/sidebar_tool_panels.dart';
import '../../shared/shell/nav_height_provider.dart';
import '../../shared/shell/nav_retap_provider.dart';
import '../../shared/shell/shell_header_provider.dart';
import '../../shared/shell/title_bar_header.dart';
import '../../shared/widgets/glaze_sheet.dart';
import '../chat/widgets/chat_stats_sheet.dart';
import '../menu/menu_actions.dart';
import '../personas/persona_list_provider.dart';
import '../plugins/screens/plugins_screen.dart';
import '../presets/preset_list_provider.dart';
import 'tools_workspace.dart';

class _PersonaInfo {
  final String name;
  final String? avatarPath;
  const _PersonaInfo({required this.name, this.avatarPath});
}

/// The persona the chat the user is in (or was last in) speaks as — a chat or
/// character binding overrides the global one there — and the global persona
/// before any chat was opened.
final _activePersonaInfoProvider = Provider<_PersonaInfo?>((ref) {
  final personas = ref.watch(personaListProvider).value ?? [];
  final activeId = ref.watch(activePersonaIdProvider);
  final connections = ref.watch(personaConnectionsProvider);
  final chat = ref.watch(lastOpenChatProvider);
  final persona = getEffectivePersona(
    personas,
    chat?.charId,
    chat?.sessionId,
    activeId,
    connections,
  );
  if (persona == null) return null;
  return _PersonaInfo(name: persona.name, avatarPath: persona.avatarPath);
});

final _resolvedPersonaAvatarPathProvider = FutureProvider<String?>((ref) async {
  final raw = ref.watch(
    _activePersonaInfoProvider.select((info) => info?.avatarPath),
  );
  if (raw == null || raw.isEmpty) return null;
  final storage = await ref.watch(imageStorageProvider.future);
  final abs = storage.absolutePath(raw);
  if (abs != null && await File(abs).exists()) return abs;
  if (await File(raw).exists()) return raw;
  return null;
});

/// The globally active preset. Watches the list (not just the id) so a rename
/// is reflected immediately without leaving the screen.
final _activePresetProvider = Provider<Preset?>((ref) {
  final activeId = ref.watch(activePresetIdProvider);
  if (activeId == null) return null;
  final presets = ref.watch(presetListProvider).value ?? const <Preset>[];
  return presets.where((p) => p.id == activeId).firstOrNull;
});

class ToolsScreen extends ConsumerStatefulWidget {
  /// Rendered inside the desktop right sidebar rather than as the middle
  /// column's route. The sidebar has no shell header, so the screen must not
  /// reserve room for one nor publish a (never-rendered) header claim, and its
  /// items open panels in the sidebar instead of navigating the whole app.
  final bool inSidebar;

  const ToolsScreen({super.key, this.inSidebar = false});

  @override
  ConsumerState<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends ConsumerState<ToolsScreen>
    with ShellHeaderMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  int get headerBranchIndex => 2;

  @override
  bool get publishesShellHeader => !widget.inSidebar;

  @override
  ShellHeaderConfig buildShellHeader() =>
      const ShellHeaderConfig(title: 'Glaze-R', desktopHidden: true);

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// From the sidebar, a tool opens as a sidebar panel; from the route it
  /// pushes `/tools/<id>`.
  void _openTool(BuildContext context, WidgetRef ref, String id) {
    if (widget.inSidebar) {
      showPanelInRightSidebar(ref, sidebarToolPanel(id));
      return;
    }
    context.push('/tools/$id');
  }

  void _openStats(BuildContext context) {
    showGlazeSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ChatStatsSheet(initialCharId: ''),
    );
  }

  /// Animates the list back to the top (guarded against a detached / multiply
  /// attached controller).
  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.positions.length != 1) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad =
        (widget.inSidebar ? 0.0 : ref.watch(navHeightProvider)) + 20;
    final personaName = ref.watch(
      _activePersonaInfoProvider.select((info) => info?.name),
    );
    final resolvedAvatar = ref.watch(_resolvedPersonaAvatarPathProvider).value;
    final presetName =
        ref.watch(_activePresetProvider.select((preset) => preset?.name)) ??
        'label_default'.tr();
    final topPad = switch ((widget.inSidebar, isDesktopLayout(context))) {
      (true, _) => 0.0,
      (false, true) =>
        TitleBarHeaderScope.of(context) ? kTitleBarHiddenHeaderHeight : 0.0,
      (false, false) => MediaQuery.paddingOf(context).top + 66,
    };

    if (!widget.inSidebar) {
      ref.listen(navReTapProvider, (_, next) {
        if (next.branchIndex == kToolsBranchIndex) _scrollToTop();
      });
    }

    final persona = ToolTile(
      icon: Icons.person_outline_rounded,
      iconWidget: resolvedAvatar == null
          ? null
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(resolvedAvatar),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.person_outline_rounded, size: 19),
              ),
            ),
      label: 'menu_personas'.tr(),
      subtitle: personaName ?? 'label_default'.tr(),
      onTap: () => _openTool(context, ref, 'personas'),
    );
    final preset = ToolTile(
      icon: Icons.tune_rounded,
      label: 'tab_presets'.tr(),
      subtitle: presetName,
      onTap: () => _openTool(context, ref, 'presets'),
    );
    final tools = [
      ToolTile(
        icon: Icons.menu_book_outlined,
        label: 'menu_lorebooks'.tr(),
        subtitle: 'tools_lorebooks_subtitle'.tr(),
        onTap: () => _openTool(context, ref, 'lorebooks'),
      ),
      ToolTile(
        icon: Icons.code_rounded,
        label: 'menu_regex'.tr(),
        subtitle: 'tools_regex_subtitle'.tr(),
        onTap: () => _openTool(context, ref, 'regex'),
      ),
      ToolTile(
        icon: Icons.widgets_outlined,
        label: 'menu_plugins'.tr(),
        subtitle: 'tools_plugins_subtitle'.tr(),
        onTap: () => openPluginsScreen(context),
      ),
      ToolTile(
        icon: Icons.bar_chart_rounded,
        label: 'stats_title'.tr(),
        subtitle: 'stats_subtitle'.tr(),
        onTap: () => _openStats(context),
      ),
      ToolTile(
        icon: Icons.help_outline_rounded,
        label: 'menu_glossary'.tr(),
        subtitle: 'menu_glossary_hint'.tr(),
        onTap: () => context.push('/tools/glossary'),
      ),
      ToolTile(
        icon: Icons.backup_outlined,
        label: 'menu_backups'.tr(),
        subtitle: 'menu_backups_hint'.tr(),
        onTap: () {
          if (!floatOnDesktop(context, 'backup')) {
            openBackupsSheet(context);
          }
        },
      ),
      ToolTile(
        icon: Icons.sync_rounded,
        label: 'menu_cloud_sync'.tr(),
        subtitle: 'menu_cloud_sync_hint'.tr(),
        onTap: () {
          if (!floatOnDesktop(context, 'sync')) {
            openCloudSyncSheet(context);
          }
        },
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ToolsWorkspace(
        inSidebar: widget.inSidebar,
        controller: _scrollController,
        topPadding: topPad + 8,
        bottomPadding: bottomPad,
        persona: persona,
        preset: preset,
        tools: tools,
      ),
    );
  }
}
