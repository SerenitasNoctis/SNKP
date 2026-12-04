import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_card.dart';
import 'package:fl_clash/tv/widgets/tv_dialogs.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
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
  final FocusNode _saveFocus = FocusNode(debugLabel: 'tv_access_save');
  final TvFocusMemory _rowMemory = TvFocusMemory();
  late final ScrollController _listController;

  var _initialized = false;
  var _installedAppsPermissionGranted = true;
  var _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _listController = sheetScrollController(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_loadPackages());
      }
    });
  }

  @override
  void dispose() {
    _listController.dispose();
    _controlsFocus.dispose();
    _permissionFocus.dispose();
    _saveFocus.dispose();
    _rowMemory.dispose();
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
      await showTvDialog<void>(
        context: context,
        title: appLocalizations.installedAppsPermissionRequired,
        message: appLocalizations.installedAppsPermissionDeniedMessage,
        actions: [
          TvDialogAction(
            label: appLocalizations.settings,
            glyph: AppGlyphs.settings,
            filled: true,
            autofocus: true,
            onPressed: () {
              Navigator.of(context).pop();
              unawaited(app?.openAppSettings());
            },
          ),
          TvDialogAction(
            label: appLocalizations.cancel,
            glyph: AppGlyphs.close,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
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
    _rowMemory.markFocused(packageName);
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
    final sortedAccept = [...accessControl.acceptList]..sort();
    final sortedReject = [...accessControl.rejectList]..sort();
    final normalized = accessControl.copyWith(
      acceptList: sortedAccept,
      rejectList: sortedReject,
    );
    if (packages.isEmpty) {
      return normalized;
    }
    final viewPackageNames = packages
        .whereVisible(
          isFilterSystemApp: accessControl.isFilterSystemApp,
          isFilterNonInternetApp: accessControl.isFilterNonInternetApp,
        )
        .map((item) => item.packageName)
        .toSet();
    return normalized.copyWithNewList(
      normalized.currentList
          .where((item) => viewPackageNames.contains(item))
          .toList()
        ..sort(),
    );
  }

  bool _applySave() {
    if (_saving) {
      return false;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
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
      if (mounted) {
        setState(() => _saving = false);
      }
      return true;
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = error.toString();
        });
      }
      return false;
    }
  }

  void _handleSave() {
    final hadSaveFocus = _saveFocus.hasFocus;
    final ok = _applySave();
    if (!ok || !mounted) {
      return;
    }
    context.showNotifier(
      context.appLocalizations.applied,
      level: MessageLevel.success,
    );
    if (hadSaveFocus) {
      final packages = ref.read(packagesProvider);
      final target = _rowMemory.resolveTarget(
        packages.map((p) => p.packageName),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        if (target != null && target.canRequestFocus) {
          target.requestFocus();
        } else if (_controlsFocus.canRequestFocus) {
          _controlsFocus.requestFocus();
        }
      });
    }
  }

  Future<void> _openPackageEditor(
    Package package,
    AccessControlProps accessControl,
  ) async {
    final appLocalizations = context.appLocalizations;
    _rowMemory.markFocused(package.packageName);
    final currentChoice = _manualState(package.packageName, accessControl);
    final modeAllow = accessControl.mode == AccessControlMode.acceptSelected;
    final includeLabel = modeAllow
        ? appLocalizations.enabled
        : appLocalizations.disabled;
    final excludeLabel = modeAllow
        ? appLocalizations.disabled
        : appLocalizations.enabled;

    await showTvMenuDialog(
      context: context,
      title: package.label,
      subtitle: package.packageName,
      options: [
        TvMenuOption(
          glyph: AppGlyphs.checkCircle,
          label: includeLabel,
          subtitle: modeAllow
              ? appLocalizations.accessControlAllowDesc
              : appLocalizations.accessControlNotAllowDesc,
          selected: currentChoice == true,
          onSelected: () => _setPackageManual(package.packageName, true),
        ),
        TvMenuOption(
          glyph: AppGlyphs.block,
          label: excludeLabel,
          selected: currentChoice == false,
          onSelected: () => _setPackageManual(package.packageName, false),
        ),
        TvMenuOption(
          glyph: AppGlyphs.remove,
          label: appLocalizations.defaultText,
          selected: currentChoice == null,
          onSelected: () => _setPackageManual(package.packageName, null),
        ),
      ],
    );
    if (!mounted) {
      return;
    }
    final restore = _rowMemory.nodeFor(package.packageName);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && restore.canRequestFocus) {
        restore.requestFocus();
      }
    });
  }

  void _setPackageManual(String packageName, bool? choice) {
    _rowMemory.markFocused(packageName);
    ref.read(accessControlStateProvider.notifier).update((state) {
      final current = Set<String>.from(state.currentList);
      final other = Set<String>.from(state.otherList);
      switch (choice) {
        case null:
          current.remove(packageName);
          other.remove(packageName);
        case true:
          current.add(packageName);
          other.remove(packageName);
        case false:
          current.remove(packageName);
          other.add(packageName);
      }
      return state.copyWithNewLists(current.toList(), other.toList());
    });
  }

  Future<void> _openFilterMenu(
    AccessControlProps accessControl,
    List<Package> viewPackages,
  ) async {
    final appLocalizations = context.appLocalizations;
    final viewNames = [for (final p in viewPackages) p.packageName];
    final allSelected =
        viewNames.isNotEmpty &&
        accessControl.currentList.toSet().containsAll(viewNames);

    await showTvMenuDialog(
      context: context,
      title: appLocalizations.options,
      options: [
        TvMenuOption(
          glyph: allSelected ? AppGlyphs.deselect : AppGlyphs.selectAll,
          label: allSelected
              ? appLocalizations.cancelSelectAll
              : appLocalizations.selectAll,
          onSelected: () {
            _update((state) {
              final current = Set<String>.from(state.currentList);
              final other = Set<String>.from(state.otherList);
              if (allSelected) {
                current.removeAll(viewNames);
              } else {
                current.addAll(viewNames);
                other.removeAll(viewNames);
              }
              return state.copyWithNewLists(current.toList(), other.toList());
            });
          },
        ),
        TvMenuOption(
          glyph: AppGlyphs.sort,
          label: '${appLocalizations.sort}: ${_sortLabel(accessControl.sort, appLocalizations)}',
          onSelected: () {
            final next = AccessSortType.values[
              (accessControl.sort.index + 1) % AccessSortType.values.length
            ];
            _update((state) => state.copyWith(sort: next));
          },
        ),
        TvMenuOption(
          glyph: AppGlyphs.appsList,
          label: appLocalizations.systemApp,
          selected: !accessControl.isFilterSystemApp,
          onSelected: () => _update(
            (state) =>
                state.copyWith(isFilterSystemApp: !state.isFilterSystemApp),
          ),
        ),
        TvMenuOption(
          glyph: AppGlyphs.wifi,
          label: appLocalizations.noNetworkApp,
          selected: !accessControl.isFilterNonInternetApp,
          onSelected: () => _update(
            (state) => state.copyWith(
              isFilterNonInternetApp: !state.isFilterNonInternetApp,
            ),
          ),
        ),
        TvMenuOption(
          glyph: AppGlyphs.reset,
          label: appLocalizations.reset,
          destructive: true,
          onSelected: () {
            final saved = ref.read(vpnSettingProvider).accessControlProps;
            ref.read(accessControlStateProvider.notifier).value = saved;
          },
        ),
      ],
    );
  }

  String _sortLabel(AccessSortType sort, AppLocalizations l) => switch (sort) {
    AccessSortType.none => l.defaultText,
    AccessSortType.name => l.name,
    AccessSortType.time => l.time,
  };

  Future<void> _handleBack() async {
    final res = await showTvDialog<bool>(
      context: context,
      title: context.appLocalizations.saveChanges,
      message: _saveError,
      actions: [
        TvDialogAction(
          glyph: AppGlyphs.check,
          label: context.appLocalizations.save,
          filled: true,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        TvDialogAction(
          glyph: AppGlyphs.delete,
          label: context.appLocalizations.discardChanges,
          destructive: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        TvDialogAction(
          glyph: AppGlyphs.close,
          label: context.appLocalizations.cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
    if (res == null || !mounted) {
      return;
    }
    if (res) {
      if (!_applySave()) {
        return;
      }
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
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
    AppLocalizations appLocalizations,
    int selectedCount,
    bool isCompact,
  ) {
    final tokens = TvThemeTokens.of(context);
    final modeText = switch (accessControl.mode) {
      AccessControlMode.acceptSelected => appLocalizations.whitelistMode,
      AccessControlMode.rejectSelected => appLocalizations.blacklistMode,
    };
    return TvRowGroup(
      padding: const EdgeInsets.all(6),
      children: [
        TvListRow(
          compact: true,
          glyph: accessControl.enable ? AppGlyphs.toggleOn : AppGlyphs.toggle,
          title: appLocalizations.accessControl,
          subtitle: isCompact
              ? null
              : _statusDescription(accessControl, appLocalizations),
          color: Colors.transparent,
          showChevron: false,
          focusNode: _controlsFocus,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              if (accessControl.enable)
                TvStatusBadge(
                  label: appLocalizations.accessControlSelectedCount(
                    selectedCount,
                  ),
                  color: tokens.colorScheme.primary.withValues(alpha: 0.14),
                  foregroundColor: tokens.colorScheme.primary,
                ),
              ExcludeFocus(
                child: IgnorePointer(
                  child: CommonSwitch(
                    value: accessControl.enable,
                    onChanged: (value) => _update(
                      (state) => state.copyWith(enable: value),
                    ),
                  ),
                ),
              ),
            ],
          ),
          onPressed: () =>
              _update((state) => state.copyWith(enable: !state.enable)),
        ),
        TvListRow(
          compact: true,
          glyph: AppGlyphs.sliders,
          title: appLocalizations.mode,
          value: modeText,
          color: Colors.transparent,
          showChevron: false,
          onPressed: () => _update(
            (state) => state.copyWith(
              mode: state.mode == AccessControlMode.acceptSelected
                  ? AccessControlMode.rejectSelected
                  : AccessControlMode.acceptSelected,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(
    List<Package> packages,
    AccessControlProps accessControl,
    bool needsInstalledAppsPermission,
    AppLocalizations appLocalizations,
  ) {
    if (!_initialized) {
      return TvStatePanel(
        glyph: AppGlyphs.appsList,
        title: appLocalizations.loading,
        loading: true,
      );
    }
    if (needsInstalledAppsPermission) {
      return TvStatePanel(
        glyph: AppGlyphs.lockOpen,
        title: appLocalizations.installedAppsPermissionRequired,
        description: appLocalizations.installedAppsPermissionDesc,
        actionLabel: appLocalizations.authorize,
        actionGlyph: AppGlyphs.lockOpen,
        actionFocusNode: _permissionFocus,
        onAction: _handleGrantInstalledAppsPermission,
      );
    }
    if (packages.isEmpty) {
      return TvStatePanel(
        glyph: AppGlyphs.appsList,
        title: appLocalizations.noData,
      );
    }
    _rowMemory.prune(
      {for (final p in packages) p.packageName},
      keepFocused: true,
    );

    return SingleChildScrollView(
      controller: _listController,
      padding: const EdgeInsets.only(bottom: tvGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < packages.length; index++) ...[
            if (index > 0) const SizedBox(height: 10),
            _AccessPackageRow(
              package: packages[index],
              manualState: _manualState(
                packages[index].packageName,
                accessControl,
              ),
              focusNode: _rowMemory.nodeFor(
                packages[index].packageName,
                debugLabel: 'tv_access_pkg_${packages[index].packageName}',
              ),
              onPressed: () => _cycleManual(packages[index].packageName),
              onLongPress: () =>
                  _openPackageEditor(packages[index], accessControl),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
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
    final savedNormalized = ref.watch(
      vpnSettingProvider.select(
        (state) => _getRealAccessControlProps(state.accessControlProps),
      ),
    );
    final currentNormalized = _getRealAccessControlProps(accessControl);
    final hasChanges = savedNormalized != currentNormalized;
    final selectedCount = accessControl.currentList
        .toSet()
        .intersection(viewPackages.map((e) => e.packageName).toSet())
        .length;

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
        subtitle: accessControl.enable
            ? _statusDescription(accessControl, appLocalizations)
            : null,
        onBack: hasChanges ? _handleBack : null,
        actions: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            if (hasChanges)
              TvButton(
                key: const ValueKey('tv_access_save_button'),
                focusNode: _saveFocus,
                glyph: AppGlyphs.check,
                label: appLocalizations.save,
                filled: true,
                loading: _saving,
                scrollIntoView: false,
                onPressed: _handleSave,
              ),
            TvButton(
              glyph: AppGlyphs.filter,
              circular: true,
              size: metrics.headerHeight,
              semanticLabel: appLocalizations.options,
              scrollIntoView: false,
              onPressed: () => _openPackageFilter(accessControl, viewPackages),
            ),
          ],
        ),
        bottomBar: _saveError == null
            ? null
            : DecoratedBox(
                decoration: ShapeDecoration(
                  color: tokens.colorScheme.errorContainer,
                  shape: AppShape.xl,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      GlyphIcon(
                        AppGlyphs.error,
                        size: 22,
                        color: tokens.colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _saveError!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TvTypography.rowSubtitle(context).copyWith(
                            color: tokens.colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        child: TvFocusScope(
          focusNode: initialFocus,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildControls(
                    accessControl,
                    appLocalizations,
                    selectedCount,
                    metrics.isCompact,
                  ),
                  SizedBox(height: metrics.gap * 0.75),
                  Expanded(
                    child: DisabledMask(
                      status: !accessControl.enable,
                      child: _buildBody(
                        viewPackages,
                        accessControl,
                        needsInstalledAppsPermission,
                        appLocalizations,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openPackageFilter(
    AccessControlProps accessControl,
    List<Package> viewPackages,
  ) {
    unawaited(_openFilterMenu(accessControl, viewPackages));
  }
}

class _AccessPackageRow extends StatelessWidget {
  const _AccessPackageRow({
    required this.package,
    required this.manualState,
    required this.focusNode,
    required this.onPressed,
    required this.onLongPress,
  });

  final Package package;
  final bool? manualState;
  final FocusNode focusNode;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final tokens = TvThemeTokens.of(context);
    final colorScheme = tokens.colorScheme;
    final (badgeLabel, badgeBg, badgeFg) = switch (manualState) {
      true => (
        appLocalizations.enabled,
        colorScheme.primary.withValues(alpha: 0.16),
        colorScheme.primary,
      ),
      false => (
        appLocalizations.disabled,
        colorScheme.errorContainer.withValues(alpha: 0.8),
        colorScheme.onErrorContainer,
      ),
      null => (
        '—',
        tokens.insetBackground,
        colorScheme.onSurfaceVariant,
      ),
    };

    return TvListRow(
      compact: true,
      focusNode: focusNode,
      leading: DecoratedBox(
        decoration: ShapeDecoration(
          color: tokens.insetBackground,
          shape: AppShape.md,
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: PackageIcon(
            packageName: package.packageName,
            size: 36,
          ),
        ),
      ),
      title: package.label,
      subtitle: package.packageName,
      showChevron: false,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          TvStatusBadge(
            label: badgeLabel,
            color: badgeBg,
            foregroundColor: badgeFg,
          ),
          ExcludeFocus(
            child: IgnorePointer(
              child: CommonCheckBox(
                value: manualState,
                tristate: true,
                onChanged: (_) {},
              ),
            ),
          ),
        ],
      ),
      onPressed: onPressed,
      onLongPress: onLongPress,
    );
  }
}
