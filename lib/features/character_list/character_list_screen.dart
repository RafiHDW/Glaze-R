import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import 'package:go_router/go_router.dart';

import '../../core/db/repositories/character_repo.dart';
import '../../core/services/character_export_helper.dart';
import '../../core/services/character_bulk_import_service.dart';
import '../../core/state/character_folder_provider.dart';
import '../../core/state/character_provider.dart';
import '../../shared/shell/desktop/desktop_layout_provider.dart';
import '../../shared/shell/header_scroll_hider.dart';
import '../../shared/shell/nav_height_provider.dart';
import '../../shared/shell/nav_retap_provider.dart';
import '../../shared/shell/shell_header_provider.dart';
import '../../shared/shell/title_bar_header.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_surface.dart';
import '../../shared/shell/scroll_to_top.dart';
import '../../shared/widgets/glaze_action_button.dart';
import '../../shared/widgets/glaze_bottom_sheet.dart';
import '../../shared/widgets/glaze_fab.dart';
import '../../shared/widgets/glaze_spinner.dart';
import '../../shared/widgets/glaze_error_dialog.dart';
import '../../shared/widgets/glaze_toast.dart';
import '../catalog/third_party_providers_provider.dart';
import '../catalog/widgets/import_url_dialog.dart';
import '../picks/widgets/picks_grid.dart';
import '../settings/app_settings_provider.dart';
import 'character_file_import_helper.dart';
import 'character_sort.dart';
import 'dropped_files_provider.dart';
import 'character_detail_screen.dart';
import 'character_editor_screen.dart';
import 'character_selection_provider.dart';
import 'filtered_characters_provider.dart';
import 'widgets/widgets.dart';
import '../../shared/widgets/glaze_sheet.dart';

class CharacterListScreen extends ConsumerStatefulWidget {
  final String? initialCharacterId;

  const CharacterListScreen({super.key, this.initialCharacterId});

  @override
  ConsumerState<CharacterListScreen> createState() =>
      _CharacterListScreenState();
}

class _CharacterListScreenState extends ConsumerState<CharacterListScreen>
    with ShellHeaderMixin {
  SortType _sortBy = SortType.date;
  SortDir _sortDir = SortDir.desc;
  String _searchQuery = '';
  bool _favOnly = false;
  String? _currentFolderId;
  String _picksTitle = 'Our Picks';
  bool _picksCanGoBack = false;
  VoidCallback? _picksGoBackFn;

  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchExpanded = false;

  /// Under the app's title bar (Windows desktop) the search is not a loupe in
  /// the header but a strip that always leads the column, and search mode
  /// follows whatever is typed in it. Kept up to date by
  /// [didChangeDependencies].
  bool _searchInStrip = false;
  String? _lastOpenedInitialCharacterId;
  bool _openingInitialCharacter = false;

  static const double _addRowHeight = 52;

  /// Height of the search strip that leads the column under the app's title
  /// bar (see [_searchInStrip]), its bottom edge included.
  static const double _kSearchStripBlock = 41.0;

  /// Room the character grid's scrollbar leaves at the top so its thumb starts
  /// below the search strip floating over the column, rather than under it.
  /// Zero unless the desktop strip is in use.
  double get _scrollbarTopPadding => _searchInStrip ? _kSearchStripBlock : 0.0;

  final _scroll = ScrollController();
  final HeaderScrollHider _headerScrollHider = HeaderScrollHider();

  @override
  void initState() {
    super.initState();
    _scheduleThumbnailBackfill();
    // The hidden flag lives in a branch-scoped provider that outlives this
    // screen, so a list left scrolled down would re-open with its header still
    // slid away. Opening the screen always starts from a visible header.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showHeader();
    });
  }

  /// Kicks off the one-time background thumbnail regeneration triggered by the
  /// higher-resolution bump (which wipes the old 512²-square thumbnails). It is
  /// fire-and-forget and self-guarded by a SharedPreferences flag, so it is a
  /// no-op on every launch after the first, and decodes off the UI isolate.
  /// Bumps the avatar version on completion so cards momentarily rendered from
  /// the full-res fallback swap over to the fresh, lighter thumbnail.
  void _scheduleThumbnailBackfill() {
    Future(() async {
      try {
        final made = await ref
            .read(charactersProvider.notifier)
            .backfillMissingAvatarThumbnails();
        if (made > 0 && mounted) bumpAvatarVersion(ref);
      } catch (_) {
        // Non-fatal: the full-resolution fallback keeps rendering correctly.
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Hides the header while scrolling down, reveals it scrolling up.
  /// Uses [HeaderScrollHider], ported from the chat header's algorithm.
  bool _onScrollNotification(ScrollNotification n) {
    final notifier = ref.read(
      shellHeaderHiddenProvider(headerBranchIndex).notifier,
    );
    _headerScrollHider.handle(n, (hidden) => notifier.state = hidden);
    return false;
  }

  /// Forces the shell header back into view (e.g. after navigating
  /// between views, where staying hidden would be jarring). Resets the hider
  /// too, otherwise it would keep believing the header is hidden and swallow
  /// the next hide, and the incoming view's scroll offset would read as one
  /// large downward scroll.
  void _showHeader() {
    _headerScrollHider.reset();
    final notifier = ref.read(
      shellHeaderHiddenProvider(headerBranchIndex).notifier,
    );
    if (notifier.state) notifier.state = false;
  }

  @override
  int get headerBranchIndex => kCharactersBranchIndex;

  @override
  ShellHeaderConfig buildShellHeader() {
    final inFolder = _currentFolderId != null;
    final inPicks = inFolder && _currentFolderId == kPicksFolderId;
    final searchStrip = _searchInStrip && !inPicks;
    final inSearch = _searchExpanded && !inPicks && !_searchInStrip;
    final folderTitle = inFolder ? _folderName(_currentFolderId!) : null;
    return ShellHeaderConfig(
      title: inSearch
          ? null
          : (inPicks ? _picksTitle : (folderTitle ?? 'header_characters'.tr())),
      titleWidget: inSearch ? _buildSearchField(context) : null,
      showBack: inFolder,
      onBack: inFolder ? _handleFolderBack : null,
      actions: inPicks || _searchInStrip
          ? null
          : [
              SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  icon: Icon(
                    _searchExpanded
                        ? Icons.close_rounded
                        : Icons.search_rounded,
                    size: 22,
                  ),
                  color: context.cs.primary,
                  onPressed: _searchExpanded ? _closeSearch : _openSearch,
                ),
              ),
            ],
      below: searchStrip
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSearchStrip(context),
                if (!inFolder) _buildAddRow(),
              ],
            )
          : !inFolder && isDesktopLayout(context)
          ? _buildAddRow()
          : null,
    );
  }

  void _openSearch() {
    setState(() => _searchExpanded = true);
    refreshShellHeader();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _searchFocus.requestFocus(),
    );
  }

  void _closeSearch() {
    _searchCtrl.clear();
    setState(() {
      _searchExpanded = false;
      _searchQuery = '';
    });
    refreshShellHeader();
  }

  void _onSearchChanged(String value) => setState(() => _searchQuery = value);

  CharacterSortField get _sortField => switch (_sortBy) {
    SortType.name => CharacterSortField.name,
    SortType.date => CharacterSortField.date,
    SortType.lastChat => CharacterSortField.lastChat,
  };

  CharacterSortDir get _sortDirEnum =>
      _sortDir == SortDir.asc ? CharacterSortDir.asc : CharacterSortDir.desc;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The window crossing between the desktop and mobile layouts moves this
    // screen in or out of the title bar with its state kept; the published
    // header has to follow, or the mobile header comes up without its loupe.
    final inStrip = TitleBarHeaderScope.of(context);
    if (inStrip != _searchInStrip) {
      _searchInStrip = inStrip;
      // Deferred: the registry cannot change while the tree is building.
      WidgetsBinding.instance.addPostFrameCallback((_) => refreshShellHeader());
    }
    _maybeOpenInitialCharacter();
  }

  @override
  void didUpdateWidget(covariant CharacterListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCharacterId != widget.initialCharacterId) {
      _openingInitialCharacter = false;
      _lastOpenedInitialCharacterId = null;
      _maybeOpenInitialCharacter();
    }
  }

  void _maybeOpenInitialCharacter() {
    final charId = widget.initialCharacterId;
    if (charId == null ||
        charId.isEmpty ||
        _openingInitialCharacter ||
        _lastOpenedInitialCharacterId == charId) {
      return;
    }

    _openingInitialCharacter = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (_searchExpanded) {
        _closeSearch();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
      }

      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted || widget.initialCharacterId != charId) return;
      _lastOpenedInitialCharacterId = charId;

      final result = await showGlazeSheet<String>(
        context: context,
        isScrollControlled: true,
        useRootNavigator: true,
        backgroundColor: Colors.transparent,
        builder: (_) => CharacterDetailScreen(charId: charId),
      );

      if (!mounted || widget.initialCharacterId != charId) return;
      _openingInitialCharacter = false;

      final uri = GoRouterState.of(context).uri;
      if (uri.path == '/characters' && uri.queryParameters['open'] == charId) {
        context.go(
          uri
              .replace(
                queryParameters: {...uri.queryParametersAll}..remove('open'),
              )
              .toString(),
        );
      }

      if (result != null && result.isNotEmpty && mounted) {
        context.go(result);
      }
    });
  }

  void _onCharactersTabReTap() {
    if (_currentFolderId != null) {
      _exitFolder();
      return;
    }
    _scroll.scrollToTop(context);
    _showHeader();
  }

  void _importPendingCharacterFiles() {
    if (!mounted) return;
    final router = GoRouter.of(context);
    final location = router.routerDelegate.currentConfiguration.uri;
    if (location.path != '/characters') return;

    final pending = ref.read(droppedCharacterFilesProvider.notifier);
    final paths = pending.state;
    if (paths.isEmpty) return;
    pending.state = const [];
    unawaited(importDroppedCharacterFiles(context, ref, paths));
  }

  @override
  Widget build(BuildContext context) {
    final navHeight = ref.watch(navHeightProvider);
    final selection = ref.watch(characterSelectionProvider);
    ref.listen(navReTapProvider, (_, next) {
      if (next.branchIndex == kCharactersBranchIndex) _onCharactersTabReTap();
    });

    // A drop can be queued before this screen mounts. Check the current queue
    // after layout so the importer can present its progress dialog safely.
    if (ref.watch(droppedCharacterFilesProvider).isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _importPendingCharacterFiles();
      });
    }

    // The shell reveals the header when this branch is re-entered (see
    // [ShellScreen]). Re-baseline the hider so it agrees, instead of holding a
    // stale `hidden` that would swallow the next hide.
    ref.listen(shellHeaderHiddenProvider(headerBranchIndex), (_, hidden) {
      if (!hidden && _headerScrollHider.hidden) _headerScrollHider.reset();
    });

    final topPad = MediaQuery.paddingOf(context).top + 74.0;
    final inFolder = _currentFolderId != null;
    final showHeaderRow = !inFolder && isDesktopLayout(context);
    final searchStrip =
        _searchInStrip && !(inFolder && _currentFolderId == kPicksFolderId);
    final contentTopPad =
        (showHeaderRow ? topPad + _addRowHeight : topPad) +
        (searchStrip ? _kSearchStripBlock : 0);

    // While inside a folder, intercept the system/gesture back so it pops out to
    // the top-level grid instead of bubbling up to the shell (which would exit
    // the app). Back events reach this branch navigator's PopScope first; when
    // not in a folder we let them bubble up to the shell's "press again to exit".
    return PopScope(
      canPop: !inFolder && !_searchExpanded && !selection.active,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selection.active) {
          ref.read(characterSelectionProvider.notifier).clear();
        } else if (_searchExpanded) {
          _closeSearch();
        } else if (inFolder) {
          _handleFolderBack();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScrollNotification,
                child: PrimaryScrollController(
                  controller: _scroll,
                  automaticallyInheritForPlatforms: TargetPlatform.values
                      .toSet(),
                  child: _buildMyCharacters(context, contentTopPad, navHeight),
                ),
              ),
            ),
            // The selection bar and the add button share the same bottom slot and
            // cross-fade/slide between each other so the panel glides in and out
            // instead of popping.
            if (_currentFolderId != kPicksFolderId)
              Positioned(
                left: 16,
                right: 16,
                bottom: navHeight + 16,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) {
                    final slide =
                        Tween<Offset>(
                          begin: const Offset(0, 0.5),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutBack,
                          ),
                        );
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(position: slide, child: child),
                    );
                  },
                  child: selection.active
                      ? _SelectionBar(
                          key: const ValueKey('selection_bar'),
                          count: selection.count,
                          onCancel: () => ref
                              .read(characterSelectionProvider.notifier)
                              .clear(),
                          onMore: () =>
                              _showSelectionActions(context, selection),
                        )
                      // Desktop moves Add into the header, so the slot
                      // there holds nothing but the selection bar.
                      : isDesktopLayout(context)
                      ? const SizedBox.shrink(
                          key: ValueKey('add_button_hidden'),
                        )
                      : Align(
                          key: const ValueKey('add_button'),
                          alignment: Alignment.centerRight,
                          child: _AddButton(
                            onTap: () => _showAddSheet(context, ref),
                          ),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Leaves the current folder view and returns to the top-level My Characters
  /// grid.
  void _exitFolder() {
    _showHeader();
    setState(() => _currentFolderId = null);
    refreshShellHeader();
  }

  /// Handles a back request (header button or system/gesture back) while inside
  /// a folder. Inside Our Picks it first steps back through the folder's own
  /// internal navigation; otherwise it pops straight out to the grid.
  void _handleFolderBack() {
    if (_currentFolderId == kPicksFolderId &&
        _picksCanGoBack &&
        _picksGoBackFn != null) {
      _picksGoBackFn!();
      return;
    }
    _exitFolder();
  }

  String? _folderName(String id) {
    if (id == kPicksFolderId) return _picksTitle;
    if (id == kFavoritesFolderId) return 'folder_favorites'.tr();
    final folders = ref.read(characterFoldersProvider).value;
    return folders?.where((f) => f.id == id).firstOrNull?.name;
  }

  Widget _buildMyCharacters(
    BuildContext context,
    double topPad,
    double navHeight,
  ) {
    if (_currentFolderId != null) {
      return _buildFolderContents(context, topPad, navHeight);
    }

    final specialsVisible = _searchQuery.isEmpty && !_favOnly;
    final showOurPicks =
        specialsVisible &&
        (ref.watch(appSettingsProvider).value?.showOurPicks ?? true);
    final hasFavorites = ref
        .watch(charactersProvider)
        .maybeWhen(
          data: (chars) => chars.any((c) => c.fav),
          orElse: () => false,
        );
    final showFavorites = specialsVisible && hasFavorites;

    if (_searchQuery.isNotEmpty || _favOnly) {
      return _buildFilteredResults(context, topPad, navHeight);
    }

    final catalogVisible = ref.watch(catalogVisibleProvider);

    final key = InfiniteCharactersKey(sort: _sortField, dir: _sortDirEnum);
    final infinite = ref.watch(infiniteCharactersProvider(key));

    return infinite.when(
      loading: () => Center(child: GlazeSpinner(color: context.cs.primary)),
      error: (e, _) => Center(
        child: Text(
          '${'title_error'.tr()}: $e',
          style: TextStyle(color: context.cs.onSurfaceVariant),
        ),
      ),
      data: (state) {
        if (state.totalCount == 0 && !showOurPicks) {
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: topPad)),
              SliverFillRemaining(
                child: _buildEmptyLibrary(context, catalogVisible),
              ),
            ],
          );
        }
        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis != Axis.vertical) return false;
            if (state.hasMore &&
                !state.isLoadingMore &&
                n.metrics.extentAfter < 600) {
              ref.read(infiniteCharactersProvider(key).notifier).loadMore();
            }
            return false;
          },
          child: CharacterGrid(
            characters: state.items,
            totalCount: state.totalCount,
            sortBy: _sortBy,
            sortDir: _sortDir,
            topPadding: topPad,
            bottomPadding: navHeight + 20,
            scrollbarTopPadding: _scrollbarTopPadding,
            favOnly: _favOnly,
            onFavOnlyToggle: () => setState(() => _favOnly = !_favOnly),
            // The grid only holds the loaded page; let the dice draw from the
            // full unfiltered library instead of just the rendered cards.
            randomPool: () => ref.read(filteredCharactersProvider(_query())),
            headerSliver: SliverToBoxAdapter(
              child: CharacterFoldersSection(
                onOpenFolder: (id) {
                  _showHeader();
                  setState(() => _currentFolderId = id);
                  refreshShellHeader();
                },
                showFavorites: showFavorites,
                onOpenFavorites: () {
                  _showHeader();
                  setState(() => _currentFolderId = kFavoritesFolderId);
                  refreshShellHeader();
                },
                showOurPicks: showOurPicks,
                onOpenPicks: () {
                  _showHeader();
                  setState(() => _currentFolderId = kPicksFolderId);
                  refreshShellHeader();
                },
                onHidePicks: () {
                  final s = ref.read(appSettingsProvider).value;
                  if (s != null) {
                    ref
                        .read(appSettingsProvider.notifier)
                        .save(s.copyWith(showOurPicks: false));
                    GlazeToast.show(context, 'our_picks_hidden_toast'.tr());
                  }
                },
              ),
            ),
            onSortDirToggle: () => setState(() {
              _sortDir = _sortDir == SortDir.asc ? SortDir.desc : SortDir.asc;
            }),
            onSortTypeChanged: (t) => setState(() => _sortBy = t),
            isLoadingMore: state.isLoadingMore,
            hasMore: state.hasMore,
            emptyState: state.totalCount == 0
                ? _buildEmptyLibrary(context, catalogVisible)
                : null,
          ),
        );
      },
    );
  }

  Widget _buildEmptyLibrary(BuildContext context, bool catalogVisible) {
    return EmptyCharacterState(
      onAdd: () => _showAddSheet(context, ref),
      onDiscover: catalogVisible ? () => context.go('/browse') : null,
    );
  }

  /// Builds the query for [filteredCharactersProvider] from current UI state.
  ///
  /// [forceFavOnly] restricts to favorited characters regardless of the active
  /// filters — used by the virtual "Favorites" folder.
  CharacterQuery _query({String? folderId, bool forceFavOnly = false}) =>
      CharacterQuery(
        search: _searchQuery,
        favOnly: forceFavOnly || _favOnly,
        sortBy: _sortBy,
        sortDir: _sortDir,
        folderId: folderId,
      );

  Widget _buildFilteredResults(
    BuildContext context,
    double topPad,
    double navHeight,
  ) {
    final chars = ref.watch(charactersProvider);
    return chars.when(
      loading: () => Center(child: GlazeSpinner(color: context.cs.primary)),
      error: (e, _) => Center(
        child: Text(
          '${'title_error'.tr()}: $e',
          style: TextStyle(color: context.cs.onSurfaceVariant),
        ),
      ),
      data: (_) {
        // Filtering + sorting happens in the (cached) provider, not here.
        final sorted = ref.watch(filteredCharactersProvider(_query()));

        if (sorted.isEmpty) {
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: topPad)),
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'no_characters'.tr(),
                        style: TextStyle(color: context.cs.onSurfaceVariant),
                      ),
                      if (_favOnly)
                        GlazeActionButton(
                          icon: Icons.favorite_border_rounded,
                          label: 'section_favorites'.tr(),
                          onTap: () => setState(() => _favOnly = false),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }
        return CharacterGrid(
          characters: sorted,
          totalCount: sorted.length,
          sortBy: _sortBy,
          sortDir: _sortDir,
          topPadding: topPad,
          bottomPadding: navHeight + 20,
          scrollbarTopPadding: _scrollbarTopPadding,
          favOnly: _favOnly,
          onFavOnlyToggle: () => setState(() => _favOnly = !_favOnly),
          onSortDirToggle: () => setState(() {
            _sortDir = _sortDir == SortDir.asc ? SortDir.desc : SortDir.asc;
          }),
          onSortTypeChanged: (t) => setState(() => _sortBy = t),
        );
      },
    );
  }

  Widget _buildFolderContents(
    BuildContext context,
    double topPad,
    double navHeight,
  ) {
    final folderId = _currentFolderId!;
    if (folderId == kPicksFolderId) {
      return PicksGrid(
        key: const ValueKey('picks_grid'),
        topPadding: topPad,
        bottomPadding: navHeight + 20,
        onFolderChanged: (title, description, canGoBack, goBackFn) {
          setState(() {
            _picksTitle = title;
            _picksCanGoBack = canGoBack;
            _picksGoBackFn = goBackFn;
          });
          refreshShellHeader();
        },
      );
    }
    final isFavorites = folderId == kFavoritesFolderId;
    final chars = ref.watch(charactersProvider);
    return chars.when(
      loading: () => Center(child: GlazeSpinner(color: context.cs.primary)),
      error: (e, _) => Center(
        child: Text(
          '${'title_error'.tr()}: $e',
          style: TextStyle(color: context.cs.onSurfaceVariant),
        ),
      ),
      data: (_) {
        // The Favorites folder is virtual: it filters on the `fav` flag rather
        // than folder membership, so it never passes a folderId downstream.
        final sorted = ref.watch(
          filteredCharactersProvider(
            isFavorites
                ? _query(forceFavOnly: true)
                : _query(folderId: folderId),
          ),
        );

        if (sorted.isEmpty) {
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: topPad)),
              SliverFillRemaining(
                child: Center(
                  child: Text(
                    isFavorites
                        ? 'folder_favorites_empty'.tr()
                        : 'folder_empty'.tr(),
                    style: TextStyle(color: context.cs.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          );
        }
        return CharacterGrid(
          characters: sorted,
          totalCount: sorted.length,
          sortBy: _sortBy,
          sortDir: _sortDir,
          topPadding: topPad,
          bottomPadding: navHeight + 20,
          scrollbarTopPadding: _scrollbarTopPadding,
          favOnly: isFavorites ? false : _favOnly,
          onFavOnlyToggle: isFavorites
              ? null
              : () => setState(() => _favOnly = !_favOnly),
          folderId: isFavorites ? null : folderId,
          onSortDirToggle: () => setState(() {
            _sortDir = _sortDir == SortDir.asc ? SortDir.desc : SortDir.asc;
          }),
          onSortTypeChanged: (t) => setState(() => _sortBy = t),
        );
      },
    );
  }

  Widget _buildSearchField(BuildContext context) {
    return TextField(
      controller: _searchCtrl,
      focusNode: _searchFocus,
      autofocus: true,
      onChanged: _onSearchChanged,
      textInputAction: TextInputAction.search,
      cursorColor: context.cs.primary,
      style: TextStyle(color: context.cs.onSurface, fontSize: 16),
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: 'search_characters'.tr(),
        hintStyle: TextStyle(color: context.cs.onSurfaceVariant, fontSize: 16),
      ),
    );
  }

  /// The search strip leading the column under the app's title bar: the same
  /// field as the left sidebar's dialog search, run edge to edge with a line
  /// under it.
  Widget _buildSearchStrip(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.bodyMedium;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The field's own fill only spans its line of text, leaving a darker
        // band under it; the strip carries the fill edge to edge instead.
        ColoredBox(
          color:
              Theme.of(context).inputDecorationTheme.fillColor ??
              context.cs.surfaceContainerHighest,
          child: SizedBox(
            height: _kSearchStripBlock - 1,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchCtrl,
              // Sized by its own even padding, like the sidebar's dialog
              // search, and centred as a whole: stretched to the strip, the
              // field left its text sitting high.
              builder: (context, value, _) => Center(
                child: TextField(
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  onChanged: _onSearchStripChanged,
                  textInputAction: TextInputAction.search,
                  cursorColor: context.cs.primary,
                  style: textStyle,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: false,
                    hintText: 'search_characters'.tr(),
                    hintStyle: textStyle?.copyWith(
                      color: context.cs.onSurfaceVariant,
                    ),
                    // Lines the loupe up with the grid's 16px gutter.
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 10),
                      child: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: context.cs.primary,
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(),
                    suffixIcon: value.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            padding: EdgeInsets.zero,
                            onPressed: _closeSearch,
                          ),
                    // Kept within the strip, so clearing never resizes it.
                    suffixIconConstraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 32,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
          ),
        ),
        Divider(height: 1, color: context.cs.outlineVariant),
      ],
    );
  }

  void _onSearchStripChanged(String value) {
    final active = value.isNotEmpty;
    if (active != _searchExpanded) setState(() => _searchExpanded = active);
    _onSearchChanged(value);
  }

  Widget _buildAddRow() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: Align(
      alignment: Alignment.centerRight,
      child: _AddButton(height: 42, onTap: () => _showAddSheet(context, ref)),
    ),
  );

  Future<void> _showAddSheet(BuildContext context, WidgetRef ref) async {
    await GlazeBottomSheet.show<void>(
      context,
      title: 'Add Character',
      items: [
        BottomSheetItem(
          icon: Icons.add_rounded,
          label: 'action_create_new'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            openCharacterCreator(context);
          },
        ),
        BottomSheetItem(
          icon: Icons.file_open_outlined,
          label: 'action_import'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _importCharacter(context, ref);
          },
        ),
        BottomSheetItem(
          icon: Icons.link_rounded,
          label: 'action_import_janitor'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            GlazeBottomSheet.show<void>(
              context,
              title: 'action_import_janitor'.tr(),
              child: const ImportUrlDialog(),
            );
          },
        ),
        BottomSheetItem(
          icon: Icons.create_new_folder_rounded,
          label: 'folder_new'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _createFolder(context, ref);
          },
        ),
      ],
    );
  }

  void _createFolder(BuildContext context, WidgetRef ref) {
    GlazeBottomSheet.show<void>(
      context,
      title: 'folder_create_title'.tr(),
      child: FolderNameDialog(
        confirmLabel: 'btn_create'.tr(),
        onSubmit: (name) =>
            ref.read(characterFolderRepoProvider).create(name: name),
      ),
    );
  }

  // ── Multi-select bulk actions ────────────────────────────────────────────

  void _showSelectionActions(
    BuildContext context,
    CharacterSelectionState selection,
  ) {
    GlazeBottomSheet.show<void>(
      context,
      title: '${selection.count} ${'selected_count'.tr()}',
      items: [
        BottomSheetItem(
          icon: Icons.share_rounded,
          label: 'action_export'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _massExport(context, selection);
          },
        ),
        BottomSheetItem(
          icon: Icons.favorite,
          label: 'action_add_fav'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _addSelectedToFavorites(context, selection);
          },
        ),
        BottomSheetItem(
          icon: Icons.create_new_folder_outlined,
          label: 'action_add_to_folder'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _addSelectedToFolder(context, selection);
          },
        ),
        BottomSheetItem(
          icon: Icons.delete_rounded,
          label: 'action_delete'.tr(),
          isDestructive: true,
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _confirmDeleteSelected(context, selection);
          },
        ),
      ],
    );
  }

  void _massExport(BuildContext context, CharacterSelectionState selection) {
    final ids = {...selection.ids};
    GlazeBottomSheet.show<void>(
      context,
      title: 'action_export'.tr(),
      items: [
        BottomSheetItem(
          icon: Icons.image_outlined,
          label: 'label_export_png'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _runMassExport(context, ids, 'png');
          },
        ),
        BottomSheetItem(
          icon: Icons.code_rounded,
          label: 'label_export_json'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _runMassExport(context, ids, 'json');
          },
        ),
        BottomSheetItem(
          icon: Icons.folder_zip_rounded,
          label: 'label_export_zip'.tr(),
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            _runMassExport(context, ids, 'zip');
          },
        ),
      ],
    );
  }

  Future<void> _runMassExport(
    BuildContext context,
    Set<String> ids,
    String format,
  ) async {
    final all = ref.read(charactersProvider).value ?? const [];
    final chars = all.where((c) => ids.contains(c.id)).toList();
    int exported = 0;
    String? lastError;
    for (final c in chars) {
      try {
        final path = await exportCharacterToFile(
          ref: ref,
          character: c,
          format: format,
        );
        // Empty path = the user cancelled the save dialog — stop the loop
        // instead of counting the file as exported (or re-prompting).
        if (path.isEmpty) break;
        exported++;
      } catch (e) {
        lastError = '$e';
      }
    }
    if (!context.mounted) return;
    ref.read(characterSelectionProvider.notifier).clear();
    if (exported > 0) {
      GlazeToast.show(
        context,
        'Exported $exported ${'count_characters'.plural(exported)}',
      );
    } else if (lastError != null) {
      GlazeToast.show(context, lastError);
    }
  }

  Future<void> _addSelectedToFavorites(
    BuildContext context,
    CharacterSelectionState selection,
  ) async {
    final all = ref.read(charactersProvider).value ?? const [];
    final notifier = ref.read(charactersProvider.notifier);
    for (final c in all.where((c) => selection.contains(c.id))) {
      if (!c.fav) await notifier.save(c.copyWith(fav: true));
    }
    if (!context.mounted) return;
    ref.read(characterSelectionProvider.notifier).clear();
    GlazeToast.show(context, 'action_add_fav'.tr());
  }

  void _addSelectedToFolder(
    BuildContext context,
    CharacterSelectionState selection,
  ) {
    final ids = {...selection.ids};
    showGlazeSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddCharactersToFolderSheet(
        characterIds: ids,
        onDone: () => ref.read(characterSelectionProvider.notifier).clear(),
      ),
    );
  }

  void _confirmDeleteSelected(
    BuildContext context,
    CharacterSelectionState selection,
  ) {
    final ids = {...selection.ids};
    final count = ids.length;
    GlazeBottomSheet.show<void>(
      context,
      title: 'action_delete'.tr(),
      bigInfo: BottomSheetBigInfo(
        icon: Icons.delete_outline,
        description:
            'Delete $count ${'count_characters'.plural(count)}? This cannot be undone.',
      ),
      items: [
        BottomSheetItem(
          label: 'btn_delete'.tr(),
          isDestructive: true,
          centered: true,
          onTap: () async {
            Navigator.of(context, rootNavigator: true).pop();
            final notifier = ref.read(charactersProvider.notifier);
            // Crumble every selected card to dust simultaneously, then batch the
            // actual deletion so the rows leave the grid in one frame (not one
            // slow row at a time).
            ref.read(characterDisintegrationProvider.notifier).mark(ids);
            // Fold the selection bar away while the cards dissolve.
            ref.read(characterSelectionProvider.notifier).clear();
            // Let the dust sweep run (matches the card's dust controller).
            await Future<void>.delayed(const Duration(milliseconds: 900));
            await notifier.removeMany(ids);
            ref.read(characterDisintegrationProvider.notifier).clear();
          },
        ),
        BottomSheetItem(
          label: 'btn_cancel'.tr(),
          centered: true,
          onTap: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      ],
    );
  }

  Future<void> _importCharacter(BuildContext context, WidgetRef ref) async {
    try {
      if (Platform.isIOS) {
        final source = await GlazeBottomSheet.show<_ImportSource>(
          context,
          title: 'onboarding_action_import'.tr(),
          items: [
            BottomSheetItem(
              icon: Icons.photo_library,
              label: 'From Gallery',
              onTap: () => Navigator.of(
                context,
                rootNavigator: true,
              ).pop(_ImportSource.gallery),
            ),
            BottomSheetItem(
              icon: Icons.folder_open,
              label: 'From Files',
              onTap: () => Navigator.of(
                context,
                rootNavigator: true,
              ).pop(_ImportSource.files),
            ),
          ],
        );
        if (source == null) return;
        if (!context.mounted) return;
        if (source == _ImportSource.gallery) {
          await _importFromGallery(context, ref);
        } else {
          await pickAndImportCharacterFiles(context, ref);
        }
      } else {
        await pickAndImportCharacterFiles(context, ref);
      }
    } catch (e) {
      if (!context.mounted) return;
      GlazeErrorDialog.show(
        context,
        e,
        prefix: 'error_import_failed_prefix'.tr(),
      );
    }
  }

  Future<void> _importFromGallery(BuildContext context, WidgetRef ref) async {
    // photo_manager exposes the ORIGINAL asset bytes (via PhotoKit on iOS).
    // image_picker re-encodes the picked photo through UIImage, which strips
    // the PNG tEXt chunks that hold the character-card JSON — so a card picked
    // from the gallery would import as a plain image. Reading originBytes keeps
    // the chunks intact while still presenting a native gallery grid.
    final permission = await PhotoManager.requestPermissionExtend();
    if (!permission.hasAccess) {
      if (!context.mounted) return;
      GlazeToast.show(
        context,
        'Photo access denied. Enable it in Settings to import from gallery.',
      );
      return;
    }
    if (!context.mounted) return;

    final assets = await AssetPicker.pickAssets(
      context,
      pickerConfig: const AssetPickerConfig(
        requestType: RequestType.image,
        maxAssets: 50,
      ),
    );
    if (!context.mounted) return;
    if (assets == null || assets.isEmpty) return;

    // Names are resolved up front (a cheap metadata read); the pixels of each
    // asset are only fetched when its turn comes, one asset at a time.
    final sources = <CharacterImportSource>[];
    for (final asset in assets) {
      var name = await asset.titleAsync;
      if (name.isEmpty) name = '${asset.id}.png';
      sources.add(
        CharacterImportSource(
          name: name,
          openBytes: () async {
            final bytes = await _loadOriginalBytes(asset);
            if (bytes == null) {
              throw StateError(
                'could not load the original (not downloaded from iCloud?)',
              );
            }
            return bytes;
          },
        ),
      );
    }

    if (!context.mounted) return;
    await runCharacterBulkImport(context, ref, sources);
  }

  /// Reads the untouched original bytes of a gallery [asset] so embedded PNG
  /// tEXt chunks survive. Falls back to the origin file, and returns null when
  /// the asset can't be materialised (e.g. an iCloud photo not yet downloaded).
  Future<Uint8List?> _loadOriginalBytes(AssetEntity asset) async {
    final origin = await asset.originBytes;
    if (origin != null) return origin;
    final file = await asset.originFile;
    return file?.readAsBytes();
  }
}

class _AddButton extends StatelessWidget {
  final VoidCallback onTap;

  /// 48 (the default) floats over the grid on mobile as a [GlazeFab]; 42 sits
  /// inline in the desktop header.
  final double height;

  const _AddButton({required this.onTap, this.height = 48});

  @override
  Widget build(BuildContext context) {
    return _buildButton(context);
  }

  Widget _buildButton(BuildContext context) {
    final compact = height < 48;
    if (!compact) {
      return GlazeFab(
        label: 'btn_add'.tr(),
        tooltip: 'btn_add'.tr(),
        onTap: onTap,
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 20),
          decoration: BoxDecoration(
            color: context.cs.primary,
            borderRadius: BorderRadius.circular(height / 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_rounded,
                color: context.cs.onPrimary,
                size: compact ? 20 : 24,
              ),
              SizedBox(width: compact ? 6 : 8),
              Text(
                'btn_add'.tr(),
                style: TextStyle(
                  color: context.cs.onPrimary,
                  fontSize: compact ? 14 : 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom selection bar shown while multi-selecting characters. Mirrors the
/// chat input bar's selection mode: a glass pill with a cancel button, the
/// selected count, and a "more" button that opens the bulk-actions sheet.
class _SelectionBar extends StatelessWidget {
  final int count;
  final VoidCallback onCancel;
  final VoidCallback onMore;

  const _SelectionBar({
    super.key,
    required this.count,
    required this.onCancel,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      elevation: 0,
      borderRadius: BorderRadius.circular(28),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(28),
        tint: context.cs.surface,
        border: Border.all(color: context.cs.primary.withValues(alpha: 0.18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              const SizedBox(width: 8),
              _CircleIconBtn(icon: Icons.close_rounded, onTap: onCancel),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '$count ${'selected_count'.tr()}',
                  style: TextStyle(
                    color: context.cs.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _CircleIconBtn(
                icon: Icons.more_horiz_rounded,
                onTap: count > 0 ? onMore : null,
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _CircleIconBtn({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 40,
        child: GlassSurface(
          borderRadius: BorderRadius.circular(20),
          tint: context.cs.surface,
          border: Border.all(color: context.cs.primary.withValues(alpha: 0.18)),
          child: Center(
            child: Icon(
              icon,
              size: 20,
              color: onTap != null
                  ? context.cs.primary
                  : context.cs.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}

enum _ImportSource { gallery, files }
