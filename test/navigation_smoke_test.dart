import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:glaze_flutter/core/navigation/router.dart';
import 'package:glaze_flutter/core/db/app_db.dart';

import 'package:glaze_flutter/features/chat_history/chat_history_screen.dart';
import 'package:glaze_flutter/features/character_list/character_list_screen.dart';
import 'package:glaze_flutter/features/diagnostics/logs_screen.dart';
import 'package:glaze_flutter/features/tools/tools_screen.dart';
import 'package:glaze_flutter/features/menu/menu_screen.dart';
import 'package:glaze_flutter/features/settings/app_settings_screen.dart';
import 'package:glaze_flutter/features/settings/theme_preset_screen.dart';
import 'package:glaze_flutter/features/menu/about_screen.dart';
import 'package:glaze_flutter/features/lorebooks/lorebook_list_screen.dart';
import 'package:glaze_flutter/features/settings/api_settings_screen.dart';
import 'package:glaze_flutter/shared/widgets/glaze_spinner.dart';
import 'package:glaze_flutter/shared/widgets/glass_nav_bar.dart';
import 'package:glaze_flutter/shared/widgets/nav_tab_button.dart';
import 'package:glaze_flutter/shared/shell/desktop/desktop_left_sidebar.dart';
import 'package:glaze_flutter/shared/shell/desktop/desktop_navigation_bar.dart';
import 'package:glaze_flutter/shared/shell/desktop/desktop_right_sidebar.dart';
import 'package:glaze_flutter/shared/shell/desktop/desktop_shell.dart';
import 'package:glaze_flutter/shared/shell/desktop/sidebar_resizer.dart';
import 'package:glaze_flutter/shared/shell/desktop/sidebar_sheet_provider.dart';
import 'package:glaze_flutter/features/personas/persona_list_screen.dart';
import 'package:glaze_flutter/features/presets/preset_list_screen.dart';

import 'helpers/pump_glaze_app.dart';
import 'helpers/test_container.dart';

class ScreenEntry {
  final String path;
  final Type screenType;
  final String parentPath;
  final String description;

  const ScreenEntry({
    required this.path,
    required this.screenType,
    required this.parentPath,
    required this.description,
  });
}

const screenRegistry = <ScreenEntry>[
  ScreenEntry(
    path: '/',
    screenType: ChatHistoryScreen,
    parentPath: '/',
    description: 'Chat history (shell tab 0)',
  ),
  ScreenEntry(
    path: '/characters',
    screenType: CharacterListScreen,
    parentPath: '/characters',
    description: 'Character list (shell tab 1)',
  ),
  ScreenEntry(
    path: '/tools',
    screenType: ToolsScreen,
    parentPath: '/tools',
    description: 'Tools (shell tab 2)',
  ),
  ScreenEntry(
    path: '/settings',
    screenType: MenuScreen,
    parentPath: '/settings',
    description: 'Settings (shell tab 3)',
  ),
  ScreenEntry(
    path: '/settings/app',
    screenType: AppSettingsScreen,
    parentPath: '/settings',
    description: 'App settings',
  ),
  ScreenEntry(
    path: '/settings/appearance',
    screenType: ThemePresetScreen,
    parentPath: '/settings',
    description: 'Theme presets',
  ),
  ScreenEntry(
    path: '/settings/about',
    screenType: AboutScreen,
    parentPath: '/settings',
    description: 'About screen',
  ),
  ScreenEntry(
    path: '/settings/api',
    screenType: ApiSettingsScreen,
    parentPath: '/settings',
    description: 'API settings',
  ),
  ScreenEntry(
    path: '/tools/personas',
    screenType: PersonaListScreen,
    parentPath: '/tools',
    description: 'Persona list',
  ),
  ScreenEntry(
    path: '/tools/presets',
    screenType: PresetListScreen,
    parentPath: '/tools',
    description: 'Preset list',
  ),
  ScreenEntry(
    path: '/tools/lorebooks',
    screenType: LorebookListScreen,
    parentPath: '/tools',
    description: 'Lorebook list',
  ),
];

/// Builds a fresh [ProviderContainer] with an in-memory DB and a **new**
/// GoRouter instance that has its own [GlobalKey<NavigatorState>]. See
/// `helpers/test_container.dart` for the implementation.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUpAll(initLocalizationOnce);

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = makeContainer(db);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  GoRouter router() => container.read(routerProvider);

  testWidgets('App starts without black/red screen', (tester) async {
    await pumpGlazeApp(tester, container: container);

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(Scaffold), findsWidgets);
    expect(find.byType(ErrorWidget), findsNothing);
  });

  group('Screen navigation coverage', () {
    for (final entry in screenRegistry) {
      testWidgets('Navigate to ${entry.description} (${entry.path})', (
        tester,
      ) async {
        await pumpGlazeApp(tester, container: container);

        router().go(entry.path);
        await pumpNavigation(tester);

        expect(
          find.byType(entry.screenType, skipOffstage: false),
          findsWidgets,
          reason:
              'Expected to find ${entry.screenType} at ${entry.path}, '
              'but it was not found. If you added a new screen, '
              'update screenRegistry in navigation_smoke_test.dart.',
        );
      });
    }
  });

  testWidgets('API settings puts its chrome up before building its tabs', (
    tester,
  ) async {
    await pumpGlazeApp(tester, container: container);

    Finder spinnerInScreen() => find.descendant(
      of: find.byType(ApiSettingsScreen, skipOffstage: false).first,
      matching: find.byType(GlazeSpinner, skipOffstage: false),
      skipOffstage: false,
    );

    // Open it once and let it finish, so the lists it reads are cached. That
    // is the case this is about: with the data already in hand, the first
    // frame used to build all three tabs of grouped settings at once, and the
    // screen appeared late because of it.
    router().go('/settings/api');
    await pumpNavigation(tester);
    expect(spinnerInScreen(), findsNothing);

    router().go('/settings');
    await pumpNavigation(tester);

    // Second open, one frame in. The data needs no loading now, so anything
    // standing in for it is this screen holding its content back until it is
    // on screen.
    router().go('/settings/api');
    await tester.pump();

    expect(find.byType(ApiSettingsScreen, skipOffstage: false), findsWidgets);
    expect(
      spinnerInScreen(),
      findsWidgets,
      reason: 'the content must not be built in the frame that opens the route',
    );

    await pumpNavigation(tester);
    expect(spinnerInScreen(), findsNothing);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets(
      '$platform exposes the same four destinations',
      (tester) async {
        final desktop = platform == TargetPlatform.windows;
        await tester.binding.setSurfaceSize(Size(desktop ? 800 : 320, 620));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await pumpGlazeApp(
          tester,
          container: container,
          prefsSeed: {'gz_force_mobile_layout': false},
        );

        final chrome = find.byType(
          desktop ? DesktopNavigationBar : GlassNavBar,
        );
        expect(chrome, findsOneWidget);
        final tabs = find.descendant(
          of: chrome,
          matching: find.byType(NavTabButton),
        );
        expect(tabs, findsNWidgets(4));
        expect(find.byType(ChatHistoryScreen), findsOneWidget);
        expect(find.byType(DesktopRecentChats), findsNothing);

        final screens = [
          ChatHistoryScreen,
          CharacterListScreen,
          ToolsScreen,
          MenuScreen,
        ];
        const labels = ['Chats', 'Characters', 'Tools', 'Settings'];
        for (final index in [1, 2, 3, 0]) {
          await tester.tap(tabs.at(index));
          await pumpNavigation(tester);
          expect(find.byType(screens[index]), findsOneWidget);
          expect(tester.widget<NavTabButton>(tabs.at(index)).isActive, isTrue);
          expect(
            tester.getSemantics(tabs.at(index)),
            isSemantics(
              label: labels[index],
              isButton: true,
              isSelected: true,
              hasTapAction: true,
            ),
          );
        }
      },
      variant: TargetPlatformVariant({platform}),
    );
  }

  testWidgets(
    'Windows docks recent chats below the navigation pills during a conversation',
    (tester) async {
      const conversation = Key('conversation');
      final route = GoRouter(
        routes: [
          ShellRoute(
            builder: (_, _, child) => DesktopShell(child: child),
            routes: [
              GoRoute(path: '/', builder: (_, _) => const SizedBox.expand()),
              GoRoute(
                path: '/chat/:charId',
                // Keep the native WebView out of this shell geometry test.
                builder: (_, _) => const SizedBox.expand(key: conversation),
              ),
            ],
          ),
        ],
      );
      final testContainer = ProviderContainer(
        parent: container,
        overrides: [routerProvider.overrideWithValue(route)],
      );
      addTearDown(testContainer.dispose);
      addTearDown(route.dispose);
      await tester.binding.setSurfaceSize(const Size(800, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpGlazeApp(
        tester,
        container: testContainer,
        prefsSeed: {'gz_force_mobile_layout': false},
      );

      final navigation = find.byType(DesktopNavigationBar);
      final recents = find.byType(DesktopRecentChats);
      expect(navigation, findsOneWidget);
      expect(recents, findsNothing);

      route.go('/chat/example');
      await pumpNavigation(tester);
      expect(find.byKey(conversation), findsOneWidget);
      expect(recents, findsOneWidget);
      expect(tester.getRect(recents).top, tester.getRect(navigation).bottom);
      expect(
        tester.getRect(recents).right,
        tester.getRect(find.byKey(conversation)).left,
      );

      final chatsTab = find
          .descendant(of: navigation, matching: find.byType(NavTabButton))
          .first;
      expect(tester.widget<NavTabButton>(chatsTab).isActive, isTrue);
      await tester.tap(chatsTab);
      await pumpNavigation(tester);
      expect(route.routeInformationProvider.value.uri.path, '/');
      expect(recents, findsNothing);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'Windows Ctrl+K searches destinations and opens the result',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpGlazeApp(tester, container: container);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await pumpNavigation(tester);

      final search = find.byWidgetPredicate(
        (widget) => widget is TextField && widget.autofocus,
      );
      expect(search, findsOneWidget);
      await tester.enterText(search, 'Tools');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await pumpNavigation(tester);
      expect(router().routeInformationProvider.value.uri.path, '/tools');
      expect(search, findsNothing);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'Windows settings section navigation stays pinned while content scrolls',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpGlazeApp(tester, container: container);
      router().go('/settings/app');
      await pumpNavigation(tester);

      final advanced = find.widgetWithText(OutlinedButton, 'Advanced');
      final fixedPosition = tester.getTopLeft(advanced);
      await tester.tap(advanced);
      await pumpNavigation(tester);

      expect(tester.getTopLeft(advanced), fixedPosition);
      final reset = find.text('Reset Glaze Settings');
      expect(reset.hitTestable(), findsOneWidget);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'Closing a desktop Tools panel restores the collapsed sidebar preference',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpGlazeApp(
        tester,
        container: container,
        prefsSeed: {
          'gz_force_mobile_layout': false,
          'gz_right_sidebar_width_collapsed': '1',
        },
      );
      router().go('/tools');
      await pumpNavigation(tester);

      container.read(rightSidebarPanelProvider.notifier).state = SidebarPanel(
        id: 'test',
        builder: (_) => const SizedBox.expand(),
      );
      await pumpNavigation(tester);
      final sidebar = find.byType(DesktopRightSidebar);
      final controller = ProviderScope.containerOf(
        tester.element(sidebar),
      ).read(rightSidebarControllerProvider);
      expect(controller.collapsed, isFalse);

      container.read(rightSidebarPanelProvider.notifier).state = null;
      await pumpNavigation(tester);
      expect(sidebar, findsNothing);
      expect(controller.collapsed, isTrue);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets('Settings opens API and tab switching restores the subpage', (
    tester,
  ) async {
    await pumpGlazeApp(tester, container: container);
    final tabs = find.descendant(
      of: find.byType(GlassNavBar),
      matching: find.byType(NavTabButton),
    );

    await tester.tap(tabs.at(3));
    await pumpNavigation(tester);
    await tester.tap(find.text('API'));
    await pumpNavigation(tester);
    expect(find.byType(ApiSettingsScreen), findsOneWidget);

    await tester.tap(tabs.at(2));
    await pumpNavigation(tester);
    expect(find.byType(ToolsScreen), findsOneWidget);
    expect(find.text('API'), findsNothing);
    expect(find.text('Glossary'), findsOneWidget);

    await tester.tap(tabs.at(3));
    await pumpNavigation(tester);
    expect(find.byType(ApiSettingsScreen), findsOneWidget);

    await tester.tap(tabs.at(3));
    await pumpNavigation(tester);
    expect(find.byType(MenuScreen), findsOneWidget);
    expect(find.byType(ApiSettingsScreen), findsNothing);
  });

  testWidgets('Legacy settings links preserve the highlight query', (
    tester,
  ) async {
    await pumpGlazeApp(tester, container: container);
    router().go('/menu/settings?highlight=language');
    await pumpNavigation(tester);
    final location = router().routeInformationProvider.value.uri;
    expect(location.path, '/settings/app');
    expect(location.queryParameters['highlight'], 'language');
    expect(find.byType(AppSettingsScreen), findsOneWidget);

    router().go('/tools/api');
    await pumpNavigation(tester);
    expect(router().routeInformationProvider.value.uri.path, '/settings/api');
    expect(find.byType(ApiSettingsScreen), findsOneWidget);
  });

  // Back navigation: sub-screens inside StatefulShellRoute branches.
  // These navigate within the shell (branch → branch), which GoRouter handles
  // without touching StatefulShellRoute's LabeledGlobalKey.
  final shellSubScreens = [
    (
      '/settings/api',
      '/settings',
      ApiSettingsScreen,
      MenuScreen,
      'API settings → Settings',
    ),
    (
      '/tools/personas',
      '/tools',
      PersonaListScreen,
      ToolsScreen,
      'Persona list → Tools',
    ),
  ];

  for (final (subPath, parentPath, subType, parentType, label)
      in shellSubScreens) {
    testWidgets('Back navigation: $label', (tester) async {
      await pumpGlazeApp(tester, container: container);

      router().go(subPath);
      await pumpNavigation(tester);

      expect(
        find.byType(subType, skipOffstage: false),
        findsWidgets,
        reason: 'Failed to navigate to $subPath for $label test',
      );

      router().go(parentPath);
      await pumpNavigation(tester);

      expect(
        find.byType(parentType, skipOffstage: false),
        findsWidgets,
        reason:
            'Back navigation for "$label" failed: '
            'expected $parentType at $parentPath after going back',
      );
    });
  }

  // Back navigation: standalone routes → shell. Tested separately because
  // GoRouter's StatefulShellRoute uses a LabeledGlobalKey that can trigger a
  // duplicate-key assertion when the shell is rebuilt within one test after
  // multiple go() calls. We therefore verify only the sub-screen itself here;
  // shell reachability is already covered by "Shell tabs are all reachable".
  testWidgets('Back navigation: App settings renders', (tester) async {
    await pumpGlazeApp(tester, container: container);
    router().go('/settings/app');
    await pumpNavigation(tester);
    expect(
      find.byType(AppSettingsScreen, skipOffstage: false),
      findsWidgets,
      reason: 'AppSettingsScreen at /settings/app not found',
    );
  });

  testWidgets('About keeps the Logs row above bottom navigation', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.padding = FakeViewPadding(
      bottom: 34 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);
    await pumpGlazeApp(tester, container: container);
    router().go('/settings/about');
    await pumpNavigation(tester);
    final list = find.descendant(
      of: find.byType(AboutScreen),
      matching: find.byType(Scrollable),
    );
    final logs = find.text('Send a report to the developers');
    await tester.scrollUntilVisible(logs, 250, scrollable: list);
    final position = tester.state<ScrollableState>(list).position;
    position.jumpTo(position.maxScrollExtent);
    await pumpNavigation(tester);

    final navBar = find.byType(GlassNavBar);
    expect(
      tester.getBottomLeft(logs).dy,
      lessThan(tester.getTopLeft(navBar).dy),
    );
    await tester.tap(logs);
    await pumpNavigation(tester);
    expect(find.byType(LogsScreen), findsOneWidget);
  });
}
