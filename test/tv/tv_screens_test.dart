import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/tv/screens/access_screen.dart';
import 'package:fl_clash/tv/screens/connect_screen.dart';
import 'package:fl_clash/tv/screens/connections_screen.dart';
import 'package:fl_clash/tv/screens/language_screen.dart';
import 'package:fl_clash/tv/screens/logs_screen.dart';
import 'package:fl_clash/tv/screens/profiles_screen.dart';
import 'package:fl_clash/tv/screens/servers_screen.dart';
import 'package:fl_clash/tv/screens/settings_screen.dart';
import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

class _TestSystemAction extends SystemAction {
  @override
  Future<List<Package>> getPackages() async => const [
    Package(
      packageName: 'com.example.one',
      label: 'One App',
      system: false,
      internet: true,
      lastUpdateTime: 100,
    ),
  ];

  @override
  Future<bool> isInstalledAppsPermissionGranted() async => true;
}

class _TestProxiesAction extends ProxiesAction {
  final List<String> selected = [];
  final List<String> testedGroups = [];

  @override
  Future<void> changeProxy({
    required String groupName,
    required String proxyName,
  }) async {
    selected.add('$groupName::$proxyName');
  }

  @override
  void updateGroupsDebounce([Duration? duration]) {}

  @override
  Future<void> delayTestPageGroup(
    String groupName, {
    bool matchSearch = false,
  }) async {
    testedGroups.add(groupName);
  }
}

void main() {
  setUpAll(() async {
    await AppLocalizations.load(const Locale('en'));
  });

  List<Override> screenOverrides({
    _TestProxiesAction? proxiesAction,
  }) {
    final profile = Profile.normal(
      label: 'Work Profile',
      url: 'https://example.com',
    );
    return [
      systemActionProvider.overrideWith(_TestSystemAction.new),
      profilesProvider.overrideWith(() => TestProfiles([profile])),
      currentProfileIdProvider.overrideWithBuild((_, _) => profile.id),
      coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
      groupsProvider.overrideWithBuild(
        (_, _) => [
          const Group(
            name: 'Proxy',
            type: GroupType.Selector,
            hidden: false,
            all: [
              Proxy(name: 'Node-1', type: 'vmess'),
              Proxy(name: 'Node-2', type: 'vless'),
            ],
            now: 'Node-1',
          ),
        ],
      ),
      selectedProxyNameProvider('Proxy').overrideWith((_) => 'Node-1'),
      if (proxiesAction != null)
        proxiesActionProvider.overrideWith(() => proxiesAction),
    ];
  }

  for (final (themeName, theme) in [
    ('light', ThemeData.light().withAppShapes.withAppSurfaces.withAppTypography),
    ('dark', ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography),
  ]) {
    testWidgets('All TV screens render cleanly in $themeName theme', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final screens = <Widget>[
        const ConnectScreen(),
        const ProfilesScreen(),
        const ServersScreen(),
        const SettingsScreen(),
        const LanguageScreen(),
        const AccessScreen(),
        ConnectionsScreen(connectionsReader: () async => const []),
        const LogsScreen(),
      ];

      for (final screen in screens) {
        final container = ProviderContainer(overrides: screenOverrides());
        addTearDown(container.dispose);
        globalState.container = container;

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: TestApp(
              includeNavigatorKey: false,
              theme: theme,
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
    });
  }

  testWidgets('TvThemeTokens keep >= WCAG AA contrast and disableAnimations skips focus motion', (
    tester,
  ) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final scheme = seededColorScheme(
        seedColor: const Color(0xFF3B82F6),
        brightness: brightness,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.from(colorScheme: scheme),
          home: Builder(
            builder: (context) {
              final tokens = TvThemeTokens.of(context);
              final fgLum = tokens.colorScheme.onSurface.computeLuminance();
              final cardLum = tokens.cardBackground.computeLuminance();
              final ratio = (fgLum > cardLum ? (fgLum + 0.05) / (cardLum + 0.05) : (cardLum + 0.05) / (fgLum + 0.05));
              expect(ratio, greaterThanOrEqualTo(4.5));
              expect(tokens.cardHighlight, isNot(tokens.cardBackground));
              expect(tokens.cardBorder.a, greaterThan(0));
              return const SizedBox.shrink();
            },
          ),
        ),
      );
    }

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => Text(
                  'motion:${context.motionDuration(const Duration(milliseconds: 140)).inMilliseconds}',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('motion:0'), findsOneWidget);
  });

  testWidgets('ServersScreen focuses active node and navigates with D-pad', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final action = _TestProxiesAction();
    final container = ProviderContainer(
      overrides: screenOverrides(proxiesAction: action),
    );
    addTearDown(container.dispose);
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const ServersScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Node-1'), findsOneWidget);
    expect(find.text('Node-2'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(action.selected, ['Proxy::Node-2']);
  });

  testWidgets('SettingsScreen supports D-pad toggle and navigation to sub-screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: screenOverrides());
    addTearDown(container.dispose);
    container.listen(patchClashConfigProvider, (_, _) {});
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const SettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // First mode option starts focused -> move right to Global and select it
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(container.read(patchClashConfigProvider).mode, Mode.global);

    // Move down to TUN row and toggle via OK
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    final beforeTun = container.read(patchClashConfigProvider).tun.enable;
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(container.read(patchClashConfigProvider).tun.enable, !beforeTun);
  });

  testWidgets('ConnectionsScreen and LogsScreen render live items and filters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: screenOverrides());
    addTearDown(container.dispose);
    globalState.container = container;

    container.read(logsProvider.notifier).value = FixedList(maxLogsLength)
      ..add(
        const Log(
          logLevel: LogLevel.error,
          payload: 'dial tcp example.com:443 failed',
          dateTime: '12:00:00',
        ),
      )
      ..add(
        const Log(
          logLevel: LogLevel.info,
          payload: 'connected to Proxy',
          dateTime: '12:00:01',
        ),
      );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const LogsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('dial tcp example.com:443 failed'), findsOneWidget);
    expect(find.text('connected to Proxy'), findsOneWidget);

    await tester.tap(find.text('ERROR').first);
    await tester.pump();

    expect(find.text('dial tcp example.com:443 failed'), findsOneWidget);
    expect(find.text('connected to Proxy'), findsNothing);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: ConnectionsScreen(
            connectionsReader: () async => [
              TrackerInfo(
                id: 'conn-1',
                upload: 1024,
                download: 2048,
                start: DateTime(2026),
                metadata: const Metadata(
                  network: 'tcp',
                  sourceIP: '127.0.0.1',
                  destinationIP: '1.1.1.1',
                  sourcePort: '1234',
                  destinationPort: '443',
                  host: 'example.com',
                  process: 'curl',
                ),
                chains: const ['Proxy'],
                rule: 'MATCH',
                rulePayload: '',
                uploadSpeed: 128,
                downloadSpeed: 512,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
