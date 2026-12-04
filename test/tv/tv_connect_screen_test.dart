import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/tv/screens/connect_screen.dart';
import 'package:fl_clash/tv/screens/profiles_screen.dart';
import 'package:fl_clash/tv/screens/servers_screen.dart';
import 'package:fl_clash/tv/screens/settings_screen.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_card.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

class _RecordingCommonAction extends CommonAction {
  int toggleCount = 0;

  @override
  void toggleRunning() {
    toggleCount++;
  }
}

void main() {
  setUpAll(() async {
    await AppLocalizations.load(const Locale('en'));
  });

  List<Override> baseOverrides({
    bool running = false,
    CoreStatus coreStatus = CoreStatus.disconnected,
    _RecordingCommonAction? commonAction,
  }) {
    final profile = Profile.normal(label: 'Main Profile', url: 'https://example.com');
    return [
      profilesProvider.overrideWith(() => TestProfiles([profile])),
      currentProfileIdProvider.overrideWithBuild((_, _) => profile.id),
      runTimeProvider.overrideWithBuild((_, _) => running ? 5000 : null),
      coreStatusProvider.overrideWithBuild((_, _) => coreStatus),
      groupsProvider.overrideWithBuild(
        (_, _) => [
          const Group(
            name: 'Proxy',
            type: GroupType.Selector,
            all: [
              Proxy(name: 'Node-A', type: 'vmess'),
              Proxy(name: 'Node-B', type: 'vless'),
            ],
            now: 'Node-A',
          ),
        ],
      ),
      if (commonAction != null)
        commonActionProvider.overrideWith(() => commonAction),
    ];
  }

  for (final (size, dpr) in const [
    (Size(1280, 720), 1.0),
    (Size(1920, 1080), 1.0),
    (Size(2560, 1440), 1.5),
    (Size(3840, 2160), 2.0),
  ]) {
    testWidgets(
      'TV screens fit ${size.width.toInt()}x${size.height.toInt()} @ $dpr without overflow',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        addTearDown(tester.view.reset);

        for (final screen in const [
          ConnectScreen(),
          ProfilesScreen(),
          ServersScreen(),
          SettingsScreen(),
        ]) {
          final container = ProviderContainer(overrides: baseOverrides());
          addTearDown(container.dispose);
          globalState.container = container;

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: TestApp(
                includeNavigatorKey: false,
                theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
                child: screen,
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        }
      },
    );
  }

  testWidgets('ConnectScreen focuses Turn on when disconnected and toggles on OK', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final action = _RecordingCommonAction();
    final container = ProviderContainer(
      overrides: baseOverrides(commonAction: action),
    );
    addTearDown(container.dispose);
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const ConnectScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Turn on'), findsOneWidget);
    expect(find.text('Disconnected'), findsWidgets);

    final focused = FocusManager.instance.primaryFocus;
    expect(focused, isNotNull);
    expect(focused!.debugLabel, 'tv_connect');

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(action.toggleCount, 1);

    // Rapid duplicate OK during transition is blocked
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(action.toggleCount, 1);

    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('ConnectScreen opens with Turn off focused when VPN already running and keeps focus on stats update', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final action = _RecordingCommonAction();
    final container = ProviderContainer(
      overrides: baseOverrides(
        running: true,
        coreStatus: CoreStatus.connected,
        commonAction: action,
      ),
    );
    addTearDown(container.dispose);
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const ConnectScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Turn off'), findsOneWidget);
    expect(find.text('Connected'), findsWidgets);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_connect');

    // Updating traffic/runtime must not steal focus away from the VPN button
    container.read(runTimeProvider.notifier).value = 12000;
    container.read(totalTrafficProvider.notifier).value = const Traffic(
      up: 2048,
      down: 8192,
    );
    await tester.pump();

    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_connect');
    expect(find.byType(TvButton), findsWidgets);
  });

  testWidgets('Traffic and runtime ticks rebuild only isolated widgets without resetting VPN button focus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: baseOverrides(
        running: true,
        coreStatus: CoreStatus.connected,
      ),
    );
    addTearDown(container.dispose);
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const ConnectScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_connect');
    final topBarBefore = tester.widget(find.byType(TvStatusBadge).first);

    container.read(runTimeProvider.notifier).value = 6000;
    container.read(trafficsProvider.notifier).addTraffic(
      const Traffic(up: 1024, down: 4096),
    );
    container.read(totalTrafficProvider.notifier).value = const Traffic(
      up: 2048,
      down: 8192,
    );
    await tester.pump();

    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_connect');
    expect(find.textContaining('00:00:06'), findsOneWidget);
    final expectedDown = 4096.traffic;
    expect(
      find.text('${expectedDown.value} ${expectedDown.unit}/s'),
      findsOneWidget,
    );
    expect(
      identical(tester.widget(find.byType(TvStatusBadge).first), topBarBefore),
      isTrue,
    );
  });

  testWidgets('Pressing Down from top Settings gear returns focus to VPN toggle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: baseOverrides());
    addTearDown(container.dispose);
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const ConnectScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_connect');

    // Move Up to top Settings gear, then Down back to VPN button
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_home_settings');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_connect');

    // Focus bottom Settings button and press Down -> returns to VPN toggle
    final bottomSettings = FocusManager.instance.rootScope.descendants.firstWhere(
      (node) => node.debugLabel == 'tv_home_bottom_settings',
    );
    bottomSettings.requestFocus();
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'tv_home_bottom_settings',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_connect');
  });

  for (final size in const [Size(1280, 720), Size(1920, 1080)]) {
    testWidgets(
      'ConnectScreen keeps all content and long profile names inside overscan safe-area at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final longProfile = Profile.normal(
          label: 'MAIN_FORK_SUBSCRIPTION_LONG_FILE_NAME_WITH_EXTRA_SUFFIX.yaml',
          url: 'https://example.com',
        );
        final container = ProviderContainer(
          overrides: [
            profilesProvider.overrideWith(() => TestProfiles([longProfile])),
            currentProfileIdProvider.overrideWithBuild((_, _) => longProfile.id),
            runTimeProvider.overrideWithBuild((_, _) => null),
            coreStatusProvider.overrideWithBuild(
              (_, _) => CoreStatus.disconnected,
            ),
            groupsProvider.overrideWithBuild(
              (_, _) => [
                const Group(
                  name: 'Very Long Proxy Group Name For TV Overscan Check',
                  type: GroupType.Selector,
                  all: [
                    Proxy(
                      name: 'Very-Long-Proxy-Node-Name-Frankfurt-01',
                      type: 'vmess',
                    ),
                  ],
                  now: 'Very-Long-Proxy-Node-Name-Frankfurt-01',
                ),
              ],
            ),
          ],
        );
        addTearDown(container.dispose);
        globalState.container = container;

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: TestApp(
              includeNavigatorKey: false,
              theme: ThemeData.dark()
                  .withAppShapes
                  .withAppSurfaces
                  .withAppTypography,
              child: const ConnectScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);

        final context = tester.element(find.byType(ConnectScreen));
        final metrics = TvMetrics.of(context);
        final safeBounds = Rect.fromLTRB(
          metrics.screenMargin,
          metrics.verticalMargin,
          size.width - metrics.screenMargin,
          size.height - metrics.verticalMargin,
        );

        for (final finder in [
          find.byType(TvButton),
          find.byType(TvListRow),
        ]) {
          for (final element in finder.evaluate()) {
            final box = element.renderObject! as RenderBox;
            final topLeft = box.localToGlobal(Offset.zero);
            final rect = topLeft & box.size;
            expect(rect.left, greaterThanOrEqualTo(safeBounds.left - 0.5));
            expect(rect.right, lessThanOrEqualTo(safeBounds.right + 0.5));
            expect(rect.top, greaterThanOrEqualTo(safeBounds.top - 0.5));
          }
        }

        // Long profile text must stay truncated within its row bounds
        final profileTextBox =
            tester.renderObject(find.textContaining('MAIN_FORK')) as RenderBox;
        final profileTopLeft = profileTextBox.localToGlobal(Offset.zero);
        expect(
          profileTopLeft.dx + profileTextBox.size.width,
          lessThanOrEqualTo(safeBounds.right),
        );
      },
    );
  }
}
