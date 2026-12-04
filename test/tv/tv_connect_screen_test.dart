import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/tv/screens/connect_screen.dart';
import 'package:fl_clash/tv/screens/profiles_screen.dart';
import 'package:fl_clash/tv/screens/servers_screen.dart';
import 'package:fl_clash/tv/screens/settings_screen.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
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
}
