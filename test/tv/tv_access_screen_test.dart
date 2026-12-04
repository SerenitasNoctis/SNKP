import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/tv/screens/access_screen.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../helpers/test_app.dart';

class _TestSystemAction extends SystemAction {
  final List<Package> _packages;

  _TestSystemAction(this._packages);

  @override
  Future<List<Package>> getPackages() async {
    ref.read(packagesProvider.notifier).value = _packages;
    return _packages;
  }

  @override
  Future<bool> isInstalledAppsPermissionGranted() async => true;
}

void main() {
  setUpAll(() async {
    await AppLocalizations.load(const Locale('en'));
  });

  List<Package> samplePackages() => const [
    Package(
      packageName: 'com.example.alpha',
      label: 'Alpha App',
      system: false,
      internet: true,
      lastUpdateTime: 100,
    ),
    Package(
      packageName: 'com.example.beta',
      label: 'Beta App',
      system: false,
      internet: true,
      lastUpdateTime: 200,
    ),
  ];

  List<Override> accessOverrides(
    List<Package> packages, {
    AccessControlProps accessControl = const AccessControlProps(enable: true),
    ProcessRules processRules = const ProcessRules.empty(),
    bool ignoreProfileProcessRules = false,
  }) => [
    systemActionProvider.overrideWith(() => _TestSystemAction(packages)),
    packagesProvider.overrideWithBuild((_, _) => packages),
    profileProcessRulesProvider.overrideWithBuild((_, _) => processRules),
    vpnSettingProvider.overrideWithBuild(
      (_, _) => VpnProps(
        accessControlProps: accessControl,
        ignoreProfileProcessRules: ignoreProfileProcessRules,
      ),
    ),
  ];

  testWidgets('Save button appears only on unsaved changes, hides when reverted, and keeps focus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: accessOverrides(samplePackages()),
    );
    addTearDown(container.dispose);
    container.listen(vpnSettingProvider, (_, _) {});
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const AccessScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final saveButtonFinder = find.byKey(
      const ValueKey('tv_access_save_button'),
    );
    expect(saveButtonFinder, findsNothing);

    // Move focus down to Alpha App row (controls -> mode -> Alpha App)
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    final focusedBeforeEdit = FocusManager.instance.primaryFocus;
    expect(focusedBeforeEdit?.debugLabel, 'tv_access_pkg_com.example.alpha');

    // Long press opens package modal and restores focus to Alpha App after closing
    await tester.longPress(find.text('Alpha App'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('com.example.alpha'), findsWidgets);
    await tester.tap(find.text('Disabled').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'tv_access_pkg_com.example.alpha',
    );
    expect(saveButtonFinder, findsOneWidget);

    // Cycle back to null (initial state) -> Save button disappears
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(saveButtonFinder, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(saveButtonFinder, findsNothing);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'tv_access_pkg_com.example.alpha',
    );

    // Change again, navigate to Save button via D-pad / Focus, and save
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(saveButtonFinder, findsOneWidget);

    // Navigate to Save button via D-pad (arrowUp from Alpha -> mode -> controls -> header Save) and save
    final saveDetector = tester.widget<FocusableActionDetector>(
      find
          .descendant(
            of: saveButtonFinder,
            matching: find.byType(FocusableActionDetector),
          )
          .first,
    );
    saveDetector.focusNode!.requestFocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tv_access_save');

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    await tester.pump();

    expect(saveButtonFinder, findsNothing);
    final savedVpn = container.read(vpnSettingProvider);
    expect(savedVpn.excludePackages, contains('com.example.alpha'));
    expect(savedVpn.accessControlProps.rejectList, contains('com.example.alpha'));
    expect(find.byType(TvListRow), findsWidgets);
  });

  testWidgets('Back with unsaved changes prompts Save / Discard / Cancel dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: accessOverrides(samplePackages()),
    );
    addTearDown(container.dispose);
    container.listen(vpnSettingProvider, (_, _) {});
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push<void>(
                      CommonRoute<void>(builder: (_) => const AccessScreen()),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Change mode to trigger unsaved state
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(
      find.byKey(const ValueKey('tv_access_save_button')),
      findsOneWidget,
    );

    // Press Back button in header (find by arrowBack glyph)
    await tester.tap(find.byType(TvButton).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Save the changes?'), findsOneWidget);
    expect(find.text('Save'), findsWidgets);
    expect(find.text('Discard the changes?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    // Choose Save -> saves and pops back
    await tester.tap(find.text('Save').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      container.read(vpnSettingProvider).accessControlProps.mode,
      AccessControlMode.acceptSelected,
    );
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('Whitelist shows only device checkbox without status badge or profile mark', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: accessOverrides(
        samplePackages(),
        accessControl: const AccessControlProps(
          enable: true,
          mode: AccessControlMode.acceptSelected,
          acceptList: ['com.example.alpha'],
        ),
        processRules: ProcessRules.names({'com.example.alpha': 'DIRECT'}),
      ),
    );
    addTearDown(container.dispose);
    container.listen(vpnSettingProvider, (_, _) {});
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const AccessScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final alphaRow = find.ancestor(
      of: find.text('Alpha App'),
      matching: find.byType(TvListRow),
    );
    expect(
      find.descendant(of: alphaRow, matching: find.byType(CommonCheckBox)),
      findsOneWidget,
    );
    expect(find.text('Enabled'), findsNothing);
    expect(
      find.byKey(const ValueKey('tv_access_profile_mark_com.example.alpha')),
      findsNothing,
    );
  });

  testWidgets('Blacklist shows non-interactive provider rule mark unless ignoreProfileProcessRules is enabled', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: accessOverrides(
        samplePackages(),
        accessControl: const AccessControlProps(
          enable: true,
          mode: AccessControlMode.rejectSelected,
        ),
        processRules: ProcessRules.names({
          'com.example.alpha': 'DIRECT',
          'com.example.beta': 'Proxy',
        }),
      ),
    );
    addTearDown(container.dispose);
    container.listen(vpnSettingProvider, (_, _) {});
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const AccessScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final alphaProfileMark = find.byKey(
      const ValueKey('tv_access_profile_mark_com.example.alpha'),
    );
    final betaProfileMark = find.byKey(
      const ValueKey('tv_access_profile_mark_com.example.beta'),
    );
    expect(alphaProfileMark, findsOneWidget);
    expect(betaProfileMark, findsOneWidget);
    expect(find.text('DIRECT'), findsOneWidget);
    expect(find.text('Proxy'), findsOneWidget);

    // Provider mark is non-focusable and uses ExcludeFocus + IgnorePointer so it never steals focus or intercepts row taps
    expect(
      find.ancestor(
        of: alphaProfileMark,
        matching: find.byType(ExcludeFocus),
      ),
      findsWidgets,
    );
    expect(
      find.ancestor(
        of: alphaProfileMark,
        matching: find.byType(IgnorePointer),
      ),
      findsWidgets,
    );

    // Tapping over the badge passes through to the row (toggles device mark) without focusing the badge
    await tester.tap(alphaProfileMark, warnIfMissed: false);
    await tester.pump();
    expect(
      container.read(accessControlStateProvider).rejectList,
      contains('com.example.alpha'),
    );

    // Enabling ignoreProfileProcessRules hides provider marks
    container.read(vpnSettingProvider.notifier).update(
          (state) => state.copyWith(ignoreProfileProcessRules: true),
        );
    await tester.pump();
    expect(alphaProfileMark, findsNothing);
    expect(betaProfileMark, findsNothing);
  });

  testWidgets('Packages rank manual selection first, then profile rules, then others, keeping stable order on tap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const packages = [
      Package(
        packageName: 'com.example.gamma',
        label: 'Gamma App',
        system: false,
        internet: true,
        lastUpdateTime: 100,
      ),
      Package(
        packageName: 'com.example.beta',
        label: 'Beta App',
        system: false,
        internet: true,
        lastUpdateTime: 200,
      ),
      Package(
        packageName: 'com.example.alpha',
        label: 'Alpha App',
        system: false,
        internet: true,
        lastUpdateTime: 300,
      ),
    ];

    final container = ProviderContainer(
      overrides: accessOverrides(
        packages,
        accessControl: const AccessControlProps(
          enable: true,
          mode: AccessControlMode.rejectSelected,
          rejectList: ['com.example.alpha'],
        ),
        processRules: ProcessRules.names({'com.example.beta': 'DIRECT'}),
      ),
    );
    addTearDown(container.dispose);
    container.listen(vpnSettingProvider, (_, _) {});
    globalState.container = container;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          theme: ThemeData.dark().withAppShapes.withAppSurfaces.withAppTypography,
          child: const AccessScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    double topOf(String label) =>
        tester.getTopLeft(find.text(label)).dy;

    // Initial order: Alpha (manual) < Beta (profile rule) < Gamma (other)
    expect(topOf('Alpha App'), lessThan(topOf('Beta App')));
    expect(topOf('Beta App'), lessThan(topOf('Gamma App')));

    // Tapping Gamma App adds manual mark but keeps order stable while screen is open
    await tester.tap(find.text('Gamma App'));
    await tester.pump();
    expect(
      container.read(accessControlStateProvider).rejectList,
      contains('com.example.gamma'),
    );
    expect(topOf('Alpha App'), lessThan(topOf('Beta App')));
    expect(topOf('Beta App'), lessThan(topOf('Gamma App')));
  });
}
