import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../catalog/catalog_models.dart';
import '../../catalog/services/janitor_provider.dart';
import '../../catalog/widgets/catalog_comments_section.dart';
import 'detail_section.dart';

/// JanitorAI comments of a catalog preview, loaded page by page as
/// [scrollController] nears the end of the profile.
class DetailComments extends StatefulWidget {
  final String characterId;
  final ScrollController scrollController;

  const DetailComments({
    super.key,
    required this.characterId,
    required this.scrollController,
  });

  @override
  State<DetailComments> createState() => _DetailCommentsState();
}

class _DetailCommentsState extends State<DetailComments> {
  final List<CatalogComment> _comments = [];
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadMore();
    });
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!widget.scrollController.hasClients) return;
    final position = widget.scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 600) _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final batch = await janitorFetchReviews(widget.characterId, page: _page);
      if (!mounted) return;
      setState(() {
        _comments.addAll(batch);
        // A full page means there may be more; a short page is the end.
        _hasMore = batch.length >= kCatalogCommentsPageSize;
        _page += 1;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailSectionHeader(title: 'section_comments'.tr()),
        CatalogCommentsView(
          comments: _comments,
          loading: _loading,
          hasMore: _hasMore,
          error: _error,
          onRetry: _loadMore,
        ),
      ],
    );
  }
}
