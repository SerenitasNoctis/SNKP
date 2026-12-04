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

  List<Override> accessOverrides(List<Package> packages) => [
    systemActionProvider.overrideWith(() => _TestSystemAction(packages)),
    packagesProvider.overrideWithBuild((_, _) => packages),
    vpnSettingProvider.overrideWithBuild(
      (_, _) => const VpnProps(
        accessControlProps: AccessControlProps(enable: true),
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
}
