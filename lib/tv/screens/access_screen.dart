import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class AccessScreen extends ConsumerStatefulWidget {
  const AccessScreen({super.key});

  @override
  ConsumerState<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends ConsumerState<AccessScreen> {
  final FocusNode _controlsFocus = FocusNode(debugLabel: 'tv_access_controls');
  final FocusNode _permissionFocus = FocusNode(
    debugLabel: 'tv_access_permission',
  );
  late final ScrollController _listController;

  var _initialized = false;
  var _installedAppsPermissionGranted = true;

  @override
  void initState() {
    super.initState();
    _listController = sheetScrollController(context);
    unawaited(_loadPackages());
  }

  @override
  void dispose() {
    _listController.dispose();
    _controlsFocus.dispose();
    _permissionFocus.dispose();
    super.dispose();
  }

  Future<void> _loadPackages() async {
    final action = ref.read(systemActionProvider.notifier);
    final packages = await action.getPackages();
    final granted =
        packages.isNotEmpty || await action.isInstalledAppsPermissionGranted();
    if (!mounted) {
      return;
    }
    setState(() {
      _installedAppsPermissionGranted = granted;
      _initialized = true;
    });
  }

  Future<void> _handleGrantInstalledAppsPermission() async {
    final appLocalizations = context.appLocalizations;
    final granted = await ref
        .read(systemActionProvider.notifier)
        .requestInstalledAppsPermission();
    if (!mounted) {
      return;
    }
    if (!granted) {
      final res = await dialogs.showMessage(
        message: TextSpan(
          text: appLocalizations.installedAppsPermissionDeniedMessage,
        ),
        confirmText: appLocalizations.settings,
      );
      if (res == true) {
        await app?.openAppSettings();
      }
      return;
    }
    await _loadPackages();
  }

  bool? _manualState(String packageName, AccessControlProps accessControl) {
    if (accessControl.currentList.contains(packageName)) {
      return true;
    }
    if (accessControl.otherList.contains(packageName)) {
      return false;
    }
    return null;
  }

  void _cycleManual(String packageName) {
    ref.read(accessControlStateProvider.notifier).update((state) {
      final current = Set<String>.from(state.currentList);
      final other = Set<String>.from(state.otherList);
      switch (_manualState(packageName, state)) {
        case null:
          current.add(packageName);
          other.remove(packageName);
        case true:
          current.remove(packageName);
          other.add(packageName);
        case false:
          other.remove(packageName);
      }
      return state.copyWithNewLists(current.toList(), other.toList());
    });
  }

  void _update(AccessControlProps Function(AccessControlProps state) update) {
    ref.read(accessControlStateProvider.notifier).update(update);
  }

  AccessControlProps _getRealAccessControlProps(
    AccessControlProps accessControl,
  ) {
    final packages = ref.read(packagesProvider);
    if (packages.isEmpty) {
      return accessControl;
    }
    final viewPackageNames = packages
        .whereVisible(
          isFilterSystemApp: accessControl.isFilterSystemApp,
          isFilterNonInternetApp: accessControl.isFilterNonInternetApp,
        )
        .map((item) => item.packageName)
        .toSet();
    return accessControl.copyWithNewList(
      accessControl.currentList
          .where((item) => viewPackageNames.contains(item))
          .toList()
        ..sort(),
    );
  }

  void _handleSave() {
    final accessControl = _getRealAccessControlProps(
      ref.read(accessControlStateProvider),
    );
    ref
        .read(vpnSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            accessControlProps: accessControl,
            excludePackages: [...accessControl.rejectList]..sort(),
            includePackages: [...accessControl.acceptList]..sort(),
          ),
        );
  }

  Future<void> _handleBack() async {
    final res = await dialogs.showCommonDialog<bool>(
      child: const _AccessSaveChangesDialog(),
    );
    if (res == null || !mounted) {
      return;
    }
    if (res) {
      _handleSave();
    }
    Navigator.of(context).pop();
  }

  String _statusDescription(
    AccessControlProps accessControl,
    AppLocalizations appLocalizations,
  ) {
    if (!accessControl.enable) {
      return appLocalizations.accessControlDisabledDesc;
    }
    return switch (accessControl.mode) {
      AccessControlMode.acceptSelected =>
        appLocalizations.accessControlAllowDesc,
      AccessControlMode.rejectSelected =>
        appLocalizations.accessControlNotAllowDesc,
    };
  }

  Widget _buildControls(
    AccessControlProps accessControl,
    bool hasChanges,
    AppLocalizations appLocalizations,
  ) {
    final modeText = switch (accessControl.mode) {
      AccessControlMode.acceptSelected => appLocalizations.whitelistMode,
      AccessControlMode.rejectSelected => appLocalizations.blacklistMode,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TvListRow(
          glyph: accessControl.enable ? AppGlyphs.toggleOn : AppGlyphs.toggle,
          title: appLocalizations.accessControl,
          subtitle: _statusDescription(accessControl, appLocalizations),
          showChevron: false,
          focusNode: _controlsFocus,
          trailing: ExcludeFocus(
            child: IgnorePointer(
              child: CommonSwitch(
                value: accessControl.enable,
                onChanged: (value) => _update(
                  (state) => state.copyWith(enable: value),
                ),
              ),
            ),
          ),
          onPressed: () =>
              _update((state) => state.copyWith(enable: !state.enable)),
        ),
        const SizedBox(height: 12),
        TvListRow(
          glyph: AppGlyphs.sliders,
          title: appLocalizations.mode,
          value: modeText,
          showChevron: false,
          onPressed: () => _update(
            (state) => state.copyWith(
              mode: state.mode == AccessControlMode.acceptSelected
                  ? AccessControlMode.rejectSelected
                  : AccessControlMode.acceptSelected,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TvButton(
              glyph: AppGlyphs.check,
              label: appLocalizations.save,
              filled: hasChanges,
              onPressed: hasChanges ? _handleSave : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPermissionStatus(AppLocalizations appLocalizations) {
    final colorScheme = context.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlyphIcon(
              AppGlyphs.lockOpen,
              size: 96,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: tvGap),
            Text(
              appLocalizations.installedAppsPermissionRequired,
              textAlign: TextAlign.center,
              style: AppTextStyle.title3.of(context),
            ),
            const SizedBox(height: 12),
            Text(
              appLocalizations.installedAppsPermissionDesc,
              textAlign: TextAlign.center,
              style: AppTextStyle.subheadline
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: tvSectionGap),
            TvButton(
              glyph: AppGlyphs.lockOpen,
              label: appLocalizations.authorize,
              filled: true,
              focusNode: _permissionFocus,
              onPressed: _handleGrantInstalledAppsPermission,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    List<Package> packages,
    AccessControlProps accessControl,
    bool needsInstalledAppsPermission,
    AppLocalizations appLocalizations,
  ) {
    if (!_initialized) {
      return const Center(child: CommonCircleLoading.page());
    }
    if (needsInstalledAppsPermission) {
      return _buildPermissionStatus(appLocalizations);
    }
    if (packages.isEmpty) {
      return Center(
        child: Text(
          appLocalizations.noData,
          style: AppTextStyle.title3.of(context).copyWith(
            color: context.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return SingleChildScrollView(
      controller: _listController,
      // A scroll view over an eager column lays out every row, so focus can
      // reach the last one and the list scrolls as it moves down.
      padding: const EdgeInsets.only(bottom: tvGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < packages.length; index++) ...[
            if (index > 0) const SizedBox(height: 12),
            TvListRow(
              glyph: AppGlyphs.appsList,
              title: packages[index].label,
              subtitle: packages[index].packageName,
              value: switch (_manualState(
                packages[index].packageName,
                accessControl,
              )) {
                true => appLocalizations.enabled,
                false => appLocalizations.disabled,
                null => '—',
              },
              valueColor:
                  _manualState(packages[index].packageName, accessControl) ==
                      true
                  ? context.colorScheme.primary
                  : context.colorScheme.onSurfaceVariant,
              showChevron: false,
              onPressed: () => _cycleManual(packages[index].packageName),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final packages = ref.watch(packagesProvider);
    final accessControl = ref.watch(accessControlStateProvider);
    final viewPackages = packages
        .getViewList(
          pinedList: const [],
          sortType: accessControl.sort,
          isFilterNonInternetApp: accessControl.isFilterNonInternetApp,
          isFilterSystemApp: accessControl.isFilterSystemApp,
        )
        .toList();
    final needsInstalledAppsPermission =
        packages.isEmpty && !_installedAppsPermissionGranted;
    final hasChanges = ref.watch(
      vpnSettingProvider.select(
        (state) =>
            _getRealAccessControlProps(state.accessControlProps) !=
            _getRealAccessControlProps(accessControl),
      ),
    );
    final initialFocus = needsInstalledAppsPermission
        ? _permissionFocus
        : _controlsFocus;
    return CommonPopScope(
      onPop: hasChanges
          ? (_) {
              _handleBack();
              return false;
            }
          : null,
      child: TvScaffold(
        title: appLocalizations.appAccessControl,
        child: TvFocusScope(
          focusNode: initialFocus,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildControls(accessControl, hasChanges, appLocalizations),
              const SizedBox(height: tvGap),
              Expanded(
                child: _buildBody(
                  viewPackages,
                  accessControl,
                  needsInstalledAppsPermission,
                  appLocalizations,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessSaveChangesDialog extends StatefulWidget {
  const _AccessSaveChangesDialog();

  @override
  State<_AccessSaveChangesDialog> createState() =>
      _AccessSaveChangesDialogState();
}

class _AccessSaveChangesDialogState extends State<_AccessSaveChangesDialog> {
  final FocusNode _saveFocus = FocusNode(debugLabel: 'tv_access_save_dialog');

  @override
  void dispose() {
    _saveFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: context.raisedSurfaceLevel.colorOf(colorScheme),
            shape: AppShape.xl,
          ),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: TvFocusScope(
              focusNode: _saveFocus,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    appLocalizations.saveChanges,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.title2.of(context, emphasized: true),
                  ),
                  const SizedBox(height: tvSectionGap),
                  TvButton(
                    glyph: AppGlyphs.check,
                    label: appLocalizations.save,
                    filled: true,
                    focusNode: _saveFocus,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: 12),
                  TvButton(
                    glyph: AppGlyphs.delete,
                    label: appLocalizations.discardChanges,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(height: 12),
                  TvButton(
                    glyph: AppGlyphs.close,
                    label: appLocalizations.cancel,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
