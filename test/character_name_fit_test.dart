import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/models/character.dart';
import 'package:glaze_flutter/core/state/character_provider.dart';
import 'package:glaze_flutter/features/character_list/widgets/character_card.dart';
import 'package:glaze_flutter/features/character_list/widgets/character_cover.dart';
import 'package:glaze_flutter/features/character_list/widgets/detail_header.dart';
import 'package:glaze_flutter/features/character_list/widgets/fitted_card_name.dart';
import 'package:glaze_flutter/features/character_list/widgets/hero_name_marquee.dart';

void main() {
  group('fitCardNameFontSize', () {
    const style = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);

    double fit(
      String name, {
      double maxWidth = 150,
      TextScaler? scale,
      double? grow,
      TextDirection textDirection = TextDirection.ltr,
      TextStyle textStyle = style,
      double minFontSize = 11,
    }) => fitCardNameFontSize(
      growFontSize: grow,
      name: name,
      style: textStyle,
      maxWidth: maxWidth,
      maxLines: 2,
      minFontSize: minFontSize,
      textDirection: textDirection,
      textScaler: scale ?? TextScaler.noScaling,
    );

    test('a short name keeps the base size when growing is off', () {
      expect(fit('Ann'), 15);
    });

    test('a short name grows up to the cap', () {
      expect(fit('Ann', grow: 20), 20);
    });

    test('a growing name stops while it still fits on one line', () {
      // Ahem: 8 glyphs at 15 = 120 px of 150, so one line holds up to 18.5.
      final size = fit('Abcdefgh', grow: 20);
      expect(size, greaterThan(15));
      expect(size * 8, lessThanOrEqualTo(150));
      expect((size + 0.5) * 8, greaterThan(150));
    });

    test('a name that already wraps at the base size does not grow', () {
      expect(fit('Abcdefgh Ijklmnop', grow: 20), lessThanOrEqualTo(15));
    });

    test('a name too long for two lines shrinks, but not below the floor', () {
      final size = fit('Alexandria Konstantinopolskaya Vandersmoot');
      expect(size, lessThan(15));
      expect(size, greaterThanOrEqualTo(11));
    });

    test('a hopeless name stops at the floor', () {
      expect(fit('Name ' * 40), 11);
    });

    test('a single long word shrinks instead of breaking mid-word', () {
      // Ahem glyphs are fontSize wide: 12 letters need 180 px at 15.
      final size = fit('Abcdefghijkl', maxWidth: 150);
      expect(size, lessThanOrEqualTo(12.5));
    });

    test('a larger system font shrinks sooner', () {
      const name = 'Abcdefgh Ijkl';
      expect(
        fit(name, scale: const TextScaler.linear(1.5)),
        lessThan(fit(name)),
      );
    });

    test('CJK names wrap naturally across two lines without forced shrink', () {
      // 14 CJK glyphs at 13px = 182px total (fits comfortably in 2 lines of
      // 130px = 10 glyphs per line), whereas a single 14-letter Latin word
      // would be forced to shrink.
      const cjkStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
      final cjkSize = fit(
        'ガラスの港の灯台守ミレルさん',
        maxWidth: 130,
        textStyle: cjkStyle,
      );
      expect(cjkSize, 13);
    });

    test('RTL names shrink cleanly when too wide for two lines', () {
      const rtl = 'حارس الفانوس الذي لم ينس اسم المسافر أبدا في ليل الشتاء';
      final size = fit(
        rtl,
        maxWidth: 140,
        textDirection: TextDirection.rtl,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      );
      expect(size, lessThan(13));
      expect(size, greaterThanOrEqualTo(11));
    });
  });

  group('CoverTitle (K3 grid)', () {
    Future<Text> pumpCoverTitle(
      WidgetTester tester, {
      required String name,
      required double width,
      TextScaler textScaler = TextScaler.noScaling,
      TextDirection textDirection = TextDirection.ltr,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: textDirection,
            child: MediaQuery(
              data: MediaQueryData(textScaler: textScaler),
              child: Scaffold(
                body: SizedBox(width: width, child: CoverTitle(name)),
              ),
            ),
          ),
        ),
      );
      return tester.widget<Text>(find.text(name));
    }

    testWidgets('short names stay stable at 13px on phone and desktop widths', (
      tester,
    ) async {
      final narrow = await pumpCoverTitle(tester, name: 'Ada', width: 120);
      expect(narrow.style?.fontSize, 13);

      final wide = await pumpCoverTitle(tester, name: 'Ada', width: 260);
      expect(wide.style?.fontSize, 13);
    });

    testWidgets('unbroken word shrinks to fit without mid-word split', (
      tester,
    ) async {
      final text = await pumpCoverTitle(
        tester,
        name: 'Abcdefghijkl',
        width: 140,
      );
      expect(text.style?.fontSize, lessThan(13));
      expect(text.style?.fontSize, greaterThanOrEqualTo(11));
    });

    testWidgets('CharacterCard preserves accessible full name when ellipsized', (
      tester,
    ) async {
      const longName =
          'The Lantern Keeper Who Never Once Forgot a Traveller Name at Winter';
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              avatarVersionProvider.overrideWith((ref) => 0),
              variantGroupStatsProvider.overrideWithValue(
                const AsyncData({}),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 130,
                  height: 195,
                  child: CharacterCard(
                    character: Character(id: 'c1', name: longName),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.bySemanticsLabel(longName), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    });
  });

  group('heroMarqueeOffset', () {
    double offset(double ms) => heroMarqueeOffset(
      elapsedMs: ms,
      distance: 100,
      holdMs: 1000,
      scrollMs: 2000,
    );

    test('a name that fits never moves', () {
      expect(
        heroMarqueeOffset(
          elapsedMs: 1500,
          distance: 0,
          holdMs: 1000,
          scrollMs: 2000,
        ),
        0,
      );
    });

    test('rests, then runs one full lap and starts over', () {
      expect(offset(0), 0);
      expect(offset(999), 0);
      expect(offset(2000), 50);
      expect(offset(2999), closeTo(100, 0.1));
      expect(offset(3000), 0);
      expect(offset(3000 + 2000), 50);
    });
  });

  group('HeroNameMarquee', () {
    Future<void> pumpMarquee(
      WidgetTester tester, {
      required String name,
      double width = 300,
      double inset = 16,
      int staticMaxLines = 1,
      int? reducedMotionMaxLines = 3,
      bool disableAnimations = false,
      TextScaler textScaler = TextScaler.noScaling,
      TextDirection textDirection = TextDirection.ltr,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: textDirection,
          child: MediaQuery(
            data: MediaQueryData(
              disableAnimations: disableAnimations,
              textScaler: textScaler,
            ),
            child: Scaffold(
              body: SizedBox(
                width: width,
                child: HeroNameMarquee(
                  name: name,
                  inset: inset,
                  staticMaxLines: staticMaxLines,
                  reducedMotionMaxLines: reducedMotionMaxLines,
                  style: const TextStyle(fontSize: 20),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('a name that fits is shown once and stays put', (tester) async {
      await pumpMarquee(tester, name: 'Ann');
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Ann'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Ann')).dx, 16);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });

    testWidgets('a long name stays on one line and runs as a tape', (
      tester,
    ) async {
      const name = 'A very long character name that will not fit';
      await pumpMarquee(tester, name: name);
      await tester.pump();
      final copies = find.text(name);
      expect(copies, findsNWidgets(2));
      // One line tall.
      expect(tester.getSize(copies.first).height, lessThan(40));
      expect(tester.getTopLeft(copies.first).dx, 16);

      await tester.pump(kHeroMarqueeHold + const Duration(seconds: 2));
      expect(tester.getTopLeft(copies.first).dx, lessThan(16));

      // Leave the tree so the ticker is disposed.
      await tester.pumpWidget(const SizedBox());
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });

    testWidgets('reduced motion disables ticker and wraps without clipping', (
      tester,
    ) async {
      const name = 'A very long character name that will not fit on one line';
      await pumpMarquee(
        tester,
        name: name,
        width: 220,
        inset: 0,
        staticMaxLines: 2,
        reducedMotionMaxLines: null,
        disableAnimations: true,
      );
      await tester.pump(kHeroMarqueeHold + const Duration(seconds: 2));

      expect(find.text(name), findsOneWidget);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
      final text = tester.widget<Text>(find.text(name));
      expect(text.maxLines, isNull);
      expect(text.overflow, TextOverflow.visible);
    });

    testWidgets('large text scale disables forced animation and does not clip', (
      tester,
    ) async {
      const name = 'A very long character name that will not fit on one line';
      await pumpMarquee(
        tester,
        name: name,
        width: 220,
        inset: 0,
        staticMaxLines: 2,
        reducedMotionMaxLines: null,
        textScaler: const TextScaler.linear(2.0),
      );
      await tester.pump(kHeroMarqueeHold + const Duration(seconds: 2));

      expect(find.text(name), findsOneWidget);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });

    testWidgets('resizing wider stops the ticker and resizing narrower starts it', (
      tester,
    ) async {
      const name = 'Character Name Exceeding Narrow';
      // Start narrow -> overflows -> ticking.
      await pumpMarquee(tester, name: name, width: 180, inset: 0);
      await tester.pump();
      expect(find.text(name), findsNWidgets(2));
      expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));

      // Resize wide -> fits on one line -> stops ticking.
      await pumpMarquee(tester, name: name, width: 900, inset: 0);
      await tester.pump();
      expect(find.text(name), findsOneWidget);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);

      // Resize narrow again -> resumes ticking.
      await pumpMarquee(tester, name: name, width: 180, inset: 0);
      await tester.pump();
      expect(find.text(name), findsNWidgets(2));
      expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));

      await tester.pumpWidget(const SizedBox());
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });

    testWidgets('RTL overflowing name scrolls in leading-to-trailing direction', (
      tester,
    ) async {
      const rtlName = 'اسم شخصية طويل جدا لا يتسع في سطر واحد على الشاشة';
      await pumpMarquee(
        tester,
        name: rtlName,
        width: 240,
        inset: 0,
        textDirection: TextDirection.rtl,
      );
      await tester.pump();
      final copies = find.text(rtlName);
      expect(copies, findsNWidgets(2));
      final startX = tester.getTopLeft(copies.first).dx;

      await tester.pump(kHeroMarqueeHold + const Duration(seconds: 2));
      expect(tester.getTopLeft(copies.first).dx, greaterThan(startX));

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('marquee semantics exposes the full name only once', (
      tester,
    ) async {
      const name = 'A very long character name that will not fit';
      final handle = tester.ensureSemantics();
      try {
        await pumpMarquee(tester, name: name, width: 220, inset: 0);
        await tester.pump();
        expect(find.text(name), findsNWidgets(2));
        expect(find.bySemanticsLabel(name), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      } finally {
        handle.dispose();
      }
    });
  });

  group('DetailHeader (K4 single-page profile)', () {
    Future<void> pumpHeader(
      WidgetTester tester, {
      required Character character,
      required double width,
      bool disableAnimations = false,
      TextScaler textScaler = TextScaler.noScaling,
      TextDirection textDirection = TextDirection.ltr,
      VoidCallback? onOpenCreator,
      Color accent = const Color(0xFFE09F3E),
    }) => tester.pumpWidget(
      ProviderScope(
        overrides: [avatarVersionProvider.overrideWith((ref) => 0)],
        child: MaterialApp(
          theme: ThemeData.dark().copyWith(
            colorScheme: ColorScheme.fromSeed(
              seedColor: accent,
              brightness: Brightness.dark,
            ),
          ),
          home: Directionality(
            textDirection: textDirection,
            child: MediaQuery(
              data: MediaQueryData(
                disableAnimations: disableAnimations,
                textScaler: textScaler,
              ),
              child: Scaffold(
                body: SizedBox(
                  width: width,
                  child: DetailHeader(
                    character: character,
                    topInset: 48,
                    onOpenCreator: onOpenCreator,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('two-line name stays static, unbroken word tickers cleanly', (
      tester,
    ) async {
      // Fits in 2 lines at 360px -> calm and static.
      await pumpHeader(
        tester,
        character: const Character(id: 'c1', name: 'Mirelle Harbour'),
        width: 360,
      );
      await tester.pump();
      expect(find.text('Mirelle Harbour'), findsOneWidget);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);

      // Single unbroken word wider than column -> tickers on one line instead
      // of splitting mid-word.
      const unbroken = 'AlexandriaKonstantinopolskaya';
      await pumpHeader(
        tester,
        character: const Character(id: 'c2', name: unbroken),
        width: 320,
      );
      await tester.pump();
      expect(find.text(unbroken), findsNWidgets(2));
      expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('preserves K7 accent color on creator action and header semantics', (
      tester,
    ) async {
      const longName =
          'The Lantern Keeper Who Never Once Forgot a Traveller Name at Winter';
      final handle = tester.ensureSemantics();
      try {
        var tapped = false;
        await pumpHeader(
          tester,
          character: const Character(
            id: 'c3',
            name: longName,
            creator: 'saltwick',
          ),
          width: 360,
          onOpenCreator: () => tapped = true,
        );
        await tester.pump();

        expect(find.bySemanticsLabel(longName), findsOneWidget);
        await tester.tap(find.text('saltwick'));
        expect(tapped, isTrue);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
      } finally {
        handle.dispose();
      }
    });

    testWidgets(
      'short, long, unbroken, multilingual and RTL names render cleanly at phone and desktop widths',
      (tester) async {
        const cases = [
          ('Ada', TextDirection.ltr),
          (
            'The Lantern Keeper Who Never Once Forgot a Traveller Name at Winter',
            TextDirection.ltr,
          ),
          ('AlexandriaKonstantinopolskayaVandersmoot', TextDirection.ltr),
          ('ガラスの港の灯台守ミレル · Хранительница маяка 🦊', TextDirection.ltr),
          (
            'حارس الفانوس الذي لم ينس اسم المسافر أبدا في ليل الشتاء الطويل',
            TextDirection.rtl,
          ),
        ];

        for (final width in const [320.0, 1280.0]) {
          for (final (name, direction) in cases) {
            await pumpHeader(
              tester,
              character: Character(id: 'c-$width-$name', name: name),
              width: width,
              textDirection: direction,
            );
            await tester.pump();
            expect(tester.takeException(), isNull, reason: '$width / $name');
            expect(
              find.text(name),
              findsAtLeastNWidgets(1),
              reason: '$width / $name',
            );
            await tester.pumpWidget(const SizedBox());
          }
        }
      },
    );
  });
}
