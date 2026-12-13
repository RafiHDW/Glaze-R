import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shell/nav_height_provider.dart';
import '../../shared/shell/nav_retap_provider.dart';
import '../../shared/shell/scroll_to_top.dart';
import '../../shared/shell/shell_header_provider.dart';
import '../../shared/widgets/glaze_spinner.dart';
import 'catalog_provider.dart';
import 'third_party_providers_provider.dart';
import 'widgets/catalog_grid.dart';

class BrowseScreen extends ConsumerWidget {
  const BrowseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(catalogPreferencesReadyProvider);
    if (!ref.watch(catalogVisibleProvider) || ready.hasError) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        final uri = GoRouter.of(
          context,
        ).routerDelegate.currentConfiguration.uri;
        if (uri.path == '/browse' &&
            (ready.hasError || !ref.read(catalogVisibleProvider))) {
          context.go(uri.replace(path: '/characters').toString());
        }
      });
      return const SizedBox.shrink();
    }
    if (!ready.hasValue) return const Center(child: GlazeSpinner());
    return const Material(
      type: MaterialType.transparency,
      child: _BrowseCatalog(),
    );
  }
}

class _BrowseCatalog extends ConsumerStatefulWidget {
  const _BrowseCatalog();
  @override
  ConsumerState<_BrowseCatalog> createState() => _BrowseCatalogState();
}

class _BrowseCatalogState extends ConsumerState<_BrowseCatalog>
    with ShellHeaderMixin {
  final _scroll = ScrollController();
  late final _query = TextEditingController(
    text: ref.read(catalogProvider).query,
  );
  bool _searching = false;
  Timer? _debounce;

  @override
  int get headerBranchIndex => kBrowseBranchIndex;

  @override
  void initState() {
    super.initState();
    _searching = _query.text.isNotEmpty;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _search(String text) {
    if (!mounted || !ref.read(catalogVisibleProvider)) return;
    final state = ref.read(catalogProvider);
    if (state.chubTimelineActive || state.query == text.trim()) return;
    ref.read(catalogProvider.notifier)
      ..setQuery(text.trim())
      ..search(reset: true);
  }

  void _toggleSearch() {
    if (_searching) {
      _debounce?.cancel();
      _query.clear();
      _search('');
    }
    setState(() => _searching = !_searching);
    refreshShellHeader();
  }

  @override
  ShellHeaderConfig buildShellHeader() {
    final locked = ref.read(catalogProvider).chubTimelineActive;
    final labels = MaterialLocalizations.of(context);
    return ShellHeaderConfig(
      title: _searching ? null : 'tab_browse'.tr(),
      titleWidget: !_searching
          ? null
          : TextField(
              controller: _query,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'catalog_search_placeholder'.tr(),
              ),
              onChanged: (value) {
                _debounce?.cancel();
                _debounce = Timer(
                  const Duration(milliseconds: 400),
                  () => _search(value),
                );
              },
              onSubmitted: _search,
            ),
      actions: [
        IconButton(
          tooltip: _searching
              ? labels.closeButtonTooltip
              : labels.searchFieldLabel,
          icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
          onPressed: locked ? null : _toggleSearch,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(catalogProvider.select((s) => s.chubTimelineActive), (
      _,
      locked,
    ) {
      if (locked && _searching) {
        _toggleSearch();
      } else {
        refreshShellHeader();
      }
    });
    ref.listen(navReTapProvider, (_, signal) {
      if (signal.branchIndex == kBrowseBranchIndex) {
        _scroll.scrollToTop(context);
      }
    });
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searching) _toggleSearch();
      },
      child: PrimaryScrollController(
        controller: _scroll,
        automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
        child: CatalogGrid(
          topPadding: MediaQuery.paddingOf(context).top + 74,
          bottomPadding: ref.watch(navHeightProvider) + 20,
        ),
      ),
    );
  }
}
