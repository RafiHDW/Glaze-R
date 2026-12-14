import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/features/catalog/catalog_models.dart';
import 'package:glaze_flutter/features/catalog/catalog_provider.dart';
import 'package:glaze_flutter/features/catalog/services/catalog_creators.dart';
import 'package:glaze_flutter/features/catalog/services/chub_provider.dart'
    show ChubAccessRestricted;
import 'package:glaze_flutter/features/catalog/services/janitor_webview_proxy.dart';
import 'package:glaze_flutter/features/catalog/third_party_providers_provider.dart';
import 'package:glaze_flutter/features/catalog/widgets/catalog_card.dart';
import 'package:glaze_flutter/features/catalog/widgets/catalog_creator_screen.dart';
import 'package:glaze_flutter/features/catalog/widgets/import_url_dialog.dart';
import 'package:glaze_flutter/shared/widgets/glaze_bottom_sheet.dart';

import 'helpers/browse_fixture.dart';
import 'helpers/character_library_fixture.dart';
import 'helpers/pump_glaze_app.dart';

/// Renders Browse with a made-up catalog, on a phone, on a narrow phone with
/// large text and on a Windows desktop, to PNG for design review.
///
/// Run with:
///   GLAZE_GOLDENS=1 flutter test --update-goldens test/browse_golden_test.dart
final bool _runGoldens = Platform.environment['GLAZE_GOLDENS'] == '1';

Future<ByteData> _font(String path) async =>
    ByteData.view(Uint8List.fromList(File(path).readAsBytesSync()).buffer);

Future<void> _loadFonts() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter'}'
      '/bin/cache/artifacts/material_fonts';
  await (FontLoader(
    'MaterialIcons',
  )..addFont(_font('$fonts/MaterialIcons-Regular.otf'))).load();
  for (final family in const ['Roboto', 'Segoe UI', 'monospace']) {
    final loader = FontLoader(family);
    for (final weight in const ['Regular', 'Medium', 'Bold']) {
      loader.addFont(_font('$fonts/Roboto-$weight.ttf'));
    }
    await loader.load();
  }
}

class _Feed implements CatalogCreatorFeed {
  final List<CatalogItem> items;
  _Feed(this.items);

  @override
  CatalogProvider get provider => CatalogProvider.chub;

  @override
  Future<CatalogCreatorFirstPage> first(CatalogFilters filters) async =>
      CatalogCreatorFirstPage(
        profile: const CatalogCreatorProfile(
          name: 'Saltwick',
          handle: 'saltwick',
          about: 'Harbour towns, bad weather and people who keep their word.',
          verified: true,
          characterCount: 12,
          followerCount: 340,
        ),
        characters: CatalogSearchResult(
          characters: items,
          total: items.length,
          hasMore: false,
        ),
      );

  @override
  Future<CatalogSearchResult> next(CatalogFilters filters) =>
      throw StateError('one page only');
}

Future<void> _shoot(LibraryFixture app, String name) async {
  // The covers fade in.
  await app.settle();
  await expectLater(
    find.byType(MaterialApp).first,
    matchesGoldenFile('goldens/browse_$name.png'),
  );
}

void main() {
  late Map<int, Uint8List> art;
  late FakeCatalog catalog;

  setUpAll(() async {
    await initLocalizationOnce();
    if (_runGoldens) await _loadFonts();
  });

  Future<LibraryFixture> open(
    WidgetTester tester, {
    Size size = const Size(360, 780),
    bool desktop = false,
    double pixelRatio = 2,
    Map<String, Object> prefs = const {},
  }) async {
    final dir = Directory.systemTemp.createTempSync('browse_golden');
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.runAsync(() async {
      art = {};
      for (var i = 0; i < 30; i++) {
        final file = File('${dir.path}/$i.png');
        await paintPortrait(file, i + 1);
        // One card without a picture.
        if (i != 4) art[i] = await file.readAsBytes();
      }
      PaintingBinding.instance.imageCache.clear();
      await cacheCatalogArt(art);
    });
    catalog = FakeCatalog();
    final app = browseApp(tester, catalog);
    await app.open(
      location: '/browse',
      size: size,
      desktop: desktop,
      pixelRatio: pixelRatio,
      prefs: {...browsePrefs, ...prefs},
    );
    return app;
  }

  testWidgets('phone', (tester) async {
    final app = await open(tester);
    final notifier = app.container.read(catalogProvider.notifier);
    await _shoot(app, 'phone');
    await app.container.read(blurNsfwImagesProvider.notifier).setBlurring(true);
    catalog
      ..items = [for (var i = 0; i < 30; i++) catalogItem(i, nsfw: i.isEven)]
      ..rewind();
    notifier.setFilters(
      const CatalogFilters(sort: 'popular', nsfw: true, tagNames: ['mystery']),
    );
    await _shoot(app, 'phone_filtered_blurred');
    await app.tap(find.byTooltip('Filters'));
    await _shoot(app, 'phone_filters');
    await app.back();
    await app.container
        .read(blurNsfwImagesProvider.notifier)
        .setBlurring(false);

    await app.tap(find.byTooltip('Search'));
    catalog
      ..items = const []
      ..rewind();
    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.pump(const Duration(milliseconds: 450));
    await _shoot(app, 'phone_search_empty');
    await app.back();

    catalog.error = StateError('Connection refused');
    unawaited(notifier.search(reset: true));
    await _shoot(app, 'phone_error');
    catalog
      ..error = null
      ..items = [for (var i = 0; i < 30; i++) catalogItem(i)]
      ..rewind()
      ..gate = Completer();
    unawaited(notifier.search(reset: true));
    await _shoot(app, 'phone_loading');
    catalog.gate!.complete();
    await app.settle();

    catalog.cardGate = Completer();
    await app.tap(find.byType(CatalogCard).first);
    await _shoot(app, 'phone_card_loading');
    catalog.cardGate!.complete();
    await _shoot(app, 'phone_card');
    await app.back();
    catalog.cardError = StateError('Connection refused');
    await app.tap(find.byType(CatalogCard).first);
    await _shoot(app, 'phone_card_error');
    await app.back();

    unawaited(
      openCatalogCreatorScreen(
        tester.element(find.byType(CatalogCard).first),
        feed: _Feed([for (var i = 0; i < 6; i++) catalogItem(i)]),
        creatorName: 'Saltwick',
      ),
    );
    await _shoot(app, 'phone_creator');
    await app.back();

    unawaited(
      GlazeBottomSheet.show<void>(
        tester.element(find.byType(CatalogCard).first),
        title: 'Import from URL',
        child: const ImportUrlDialog(),
      ),
    );
    await _shoot(app, 'phone_import_url');
    await app.back();
    await app.finish();
  }, skip: !_runGoldens);

  testWidgets('phone, Janitor.AI login gates', (tester) async {
    final app = await open(
      tester,
      prefs: const {'gz_catalog_provider': 'janitor', 'janitorSource': 'local'},
    );
    await _shoot(app, 'phone_janitor');
    catalog.cardError = const JanitorAuthException();
    await app.tap(find.byType(CatalogCard).first);
    await _shoot(app, 'phone_login_required');
    await app.back();
    catalog.error = const JanitorAuthException();
    unawaited(app.container.read(catalogProvider.notifier).search(reset: true));
    await _shoot(app, 'phone_session_expired');
    await app.finish();
  }, skip: !_runGoldens);

  testWidgets('phone, Chub access notices', (tester) async {
    final app = await open(tester);
    for (final (signedIn, name) in const [
      (false, 'phone_chub_login_required'),
      (true, 'phone_chub_age_required'),
    ]) {
      catalog.cardError = ChubAccessRestricted(signedIn: signedIn);
      await app.tap(find.byType(CatalogCard).first);
      await _shoot(app, name);
      await app.back();
    }
    await app.finish();
  }, skip: !_runGoldens);

  testWidgets('narrow phone, doubled text, long names', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final app = await open(tester, size: const Size(320, 640));
    catalog
      ..items = [
        for (var i = 0; i < 30; i++)
          catalogItem(i).copyWith(
            name: 'The Lantern Keeper Who Never Once Forgot a Traveller',
            creator: 'somebody-with-a-long-handle',
          ),
      ]
      ..rewind();
    final notifier = app.container.read(catalogProvider.notifier);
    unawaited(notifier.search(reset: true));
    await _shoot(app, 'narrow');
    catalog.error = StateError('Connection refused');
    unawaited(notifier.search(reset: true));
    await _shoot(app, 'narrow_error');
    await app.finish();
  }, skip: !_runGoldens);

  testWidgets(
    'windows',
    (tester) async {
      final app = await open(
        tester,
        size: const Size(1440, 900),
        desktop: true,
        pixelRatio: 1,
      );
      await _shoot(app, 'windows');
      await app.tap(find.byType(CatalogCard).first);
      await _shoot(app, 'windows_card');
      await app.back();
      unawaited(
        openCatalogCreatorScreen(
          tester.element(find.byType(CatalogCard).first),
          feed: _Feed([for (var i = 0; i < 6; i++) catalogItem(i)]),
          creatorName: 'Saltwick',
        ),
      );
      await _shoot(app, 'windows_creator');
      await app.finish();
    },
    skip: !_runGoldens,
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
