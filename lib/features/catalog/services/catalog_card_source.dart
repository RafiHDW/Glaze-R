import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../catalog_models.dart';
import 'chub_provider.dart';
import 'datacat/datacat_cards.dart';
import 'datacat_provider.dart';
import 'janitor_provider.dart';
import 'janny_provider.dart';

/// Where a previewed card is read from, one call per catalog source. Behind a
/// provider so a preview can be shown without reaching the sites.
class CatalogCardSource {
  const CatalogCardSource();

  Future<DownloadedCharacter> janny(String id, String? slug) =>
      jannyFetchCharacter(id, slug);

  Future<DownloadedCharacter> chub(String fullPath, {String? apiKey}) =>
      chubGetCharacter(fullPath, apiKey: apiKey);

  Future<DownloadedCharacter> datacat(
    String id, {
    String? sourceKind,
    required DatacatLeaseProvider obtainLease,
  }) => datacatFetchCard(id, sourceKind: sourceKind, obtainLease: obtainLease);

  Future<Map<String, dynamic>> janitorMeta(String id) =>
      janitorFetchCharacterMeta(id);

  /// DataCat's copy of the card at [url], scraped on demand when it has none.
  Future<ExtractionResult> datacatCopy(
    String url, {
    void Function(String phase)? onPhaseChange,
  }) => datacatExtractAndPoll(url, onPhaseChange: onPhaseChange);
}

final catalogCardSourceProvider = Provider<CatalogCardSource>(
  (ref) => const CatalogCardSource(),
);
