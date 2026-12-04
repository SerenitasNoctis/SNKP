import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_card.dart';
import 'package:fl_clash/tv/widgets/tv_dialogs.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_focusable.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ServersScreen extends ConsumerStatefulWidget {
  const ServersScreen({super.key});

  @override
  ConsumerState<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends ConsumerState<ServersScreen> {
  final TvFocusMemory _rowMemory = TvFocusMemory();
  final FocusNode _emptyFocus = FocusNode(debugLabel: 'tv_servers_empty');
  late final ScrollController _listController;
  final Map<String, GlobalKey> _chipKeys = {};

  String? _groupName;
  String? _shownGroupName;
  var _revealed = false;

  @override
  void initState() {
    super.initState();
    _listController = sheetScrollController(context);
  }

  @override
  void dispose() {
    _listController.dispose();
    _emptyFocus.dispose();
    _rowMemory.dispose();
    super.dispose();
  }

  void _select(Group group, Proxy proxy) {
    final action = ref.read(proxiesActionProvider.notifier);
    if (group.type.isComputedSelected || group.type == GroupType.Selector) {
      final currentProxyName = ref.read(proxyNameProvider(group.name));
      final nextProxyName = group.type.isComputedSelected
          ? (currentProxyName == proxy.name ? '' : proxy.name)
          : proxy.name;
      unawaited(
        action
            .changeProxy(groupName: group.name, proxyName: nextProxyName)
            .whenComplete(action.updateGroupsDebounce),
      );
      Navigator.of(context).pop();
      return;
    }
    dialogs.showNotifier(
      context.appLocalizations.notSelectedTip,
      level: MessageLevel.warning,
    );
  }

  void _selectGroup(Group group) {
    if (group.name == _groupName) {
      return;
    }
    setState(() => _groupName = group.name);
    ref
        .read(proxiesActionProvider.notifier)
        .updateCurrentGroupName(group.name);
  }

  void _testDelays(Group? group) {
    if (group == null) {
      return;
    }
    unawaited(
      ref
          .read(proxiesActionProvider.notifier)
          .delayTestPageGroup(group.name, matchSearch: false),
    );
  }

  Future<void> _openGroupPicker(List<Group> groups, Group? current) async {
    final appLocalizations = context.appLocalizations;
    await showTvMenuDialog(
      context: context,
      title: appLocalizations.proxyGroup,
      options: [
        for (final group in groups)
          TvMenuOption(
            glyph: AppGlyphs.proxies,
            label: group.name,
            subtitle:
                '${group.type.name}  ·  ${group.all.length}',
            selected: group.name == current?.name,
            onSelected: () => _selectGroup(group),
          ),
      ],
    );
  }

  Future<void> _openProxyDetails(Group group, Proxy proxy, bool selected) async {
    final appLocalizations = context.appLocalizations;
    _rowMemory.markFocused('${group.name}::${proxy.name}');
    await showTvMenuDialog(
      context: context,
      title: proxy.name,
      subtitle: '${proxy.type}  ·  ${group.name}',
      options: [
        TvMenuOption(
          glyph: AppGlyphs.checkCircle,
          label: appLocalizations.select,
          selected: selected,
          onSelected: () => _select(group, proxy),
        ),
        TvMenuOption(
          glyph: AppGlyphs.bolt,
          label: appLocalizations.delayTest,
          onSelected: () => unawaited(
            ref
                .read(proxiesActionProvider.notifier)
                .proxyDelayTest(proxy, group.testUrl),
          ),
        ),
      ],
    );
  }

  GlobalKey _chipKeyOf(String name) {
    return _chipKeys.putIfAbsent(name, GlobalKey.new);
  }

  Group? _resolveGroup(List<Group> groups, String? name) {
    final named = groups.getGroup(name ?? '');
    if (named != null) {
      return named;
    }
    for (final group in groups) {
      if (group.all.isNotEmpty) {
        return group;
      }
    }
    return groups.isEmpty ? null : groups.first;
  }

  void _scheduleLayout(String? groupName, int targetIndex, FocusNode? targetNode) {
    if (groupName != _shownGroupName) {
      _shownGroupName = groupName;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        if (_listController.hasClients) {
          _listController.jumpTo(0);
        }
        _revealSelectedChip(groupName);
      });
    }
    if (!_revealed && targetIndex >= 0 && targetNode != null) {
      _revealed = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focusInitial(targetIndex, targetNode),
      );
    }
  }

  void _revealSelectedChip(String? groupName) {
    final chipContext = _chipKeys[groupName]?.currentContext;
    if (chipContext == null) {
      return;
    }
    unawaited(
      Scrollable.ensureVisible(
        chipContext,
        alignment: 0.5,
        duration: commonDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _focusInitial(int index, FocusNode targetNode) {
    if (!mounted) {
      return;
    }
    _scrollToIndex(index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (targetNode.canRequestFocus) {
        targetNode.requestFocus();
      }
    });
  }

  void _scrollToIndex(int index) {
    if (!_listController.hasClients) {
      return;
    }
    final metrics = TvMetrics.of(context);
    final extent = metrics.compactRowHeight + 10;
    final position = _listController.position;
    final target = index * extent;
    final visibleEnd = position.pixels + position.viewportDimension;
    if (target >= position.pixels && target + extent <= visibleEnd) {
      return;
    }
    _listController.jumpTo(
      target.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final metrics = TvMetrics.of(context);
    final groups = ref.watch(currentGroupsStateProvider).value;
    final profile = ref.watch(currentProfileProvider);
    final sortType = ref.watch(
      proxiesStyleSettingProvider.select((state) => state.sortType),
    );
    final group = _resolveGroup(
      groups,
      _groupName ?? profile?.currentGroupName,
    );
    final proxies = group?.all ?? const <Proxy>[];
    final selectedName = group == null
        ? null
        : ref.watch(selectedProxyNameProvider(group.name));
    final selectedIndex = selectedName == null
        ? -1
        : proxies.indexWhere((proxy) => proxy.name == selectedName);
    final fallbackIndex = proxies.isEmpty ? -1 : 0;
    final targetIndex = selectedIndex >= 0 ? selectedIndex : fallbackIndex;
    final targetName = targetIndex >= 0 ? proxies[targetIndex].name : null;

    final proxyKeys = {
      if (group != null)
        for (final proxy in proxies) '${group.name}::${proxy.name}',
    };
    _rowMemory.prune(proxyKeys);

    final targetNode = group != null && targetName != null
        ? _rowMemory.nodeFor('${group.name}::$targetName')
        : null;
    _scheduleLayout(group?.name, targetIndex, targetNode);

    final isTesting = ref.watch(
      delayTestingGroupsProvider.select(
        (state) => state.contains(group?.name ?? ''),
      ),
    );

    final emptyTip = TvStatePanel(
      glyph: AppGlyphs.proxies,
      title: appLocalizations.nullTip(appLocalizations.proxies),
      description: appLocalizations.proxyGroupsAfterStart,
    );

    final Widget content = groups.isEmpty
        ? emptyTip
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GroupBar(
                groups: groups,
                selectedName: group?.name,
                chipKeyOf: _chipKeyOf,
                onSelected: _selectGroup,
                onOpenAll: () => _openGroupPicker(groups, group),
              ),
              SizedBox(height: metrics.gap * 0.75),
              Expanded(
                child: proxies.isEmpty
                    ? emptyTip
                    : TvFocusScope(
                        focusNode: targetNode ?? _emptyFocus,
                        child: SingleChildScrollView(
                          controller: _listController,
                          padding: const EdgeInsets.only(bottom: tvGap),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final proxy in proxies) ...[
                                _ServerRow(
                                  group: group!,
                                  proxy: proxy,
                                  selected: proxy.name == selectedName,
                                  focusNode: _rowMemory.nodeFor(
                                    '${group.name}::${proxy.name}',
                                  ),
                                  onPressed: () => _select(group, proxy),
                                  onLongPress: () => _openProxyDetails(
                                    group,
                                    proxy,
                                    proxy.name == selectedName,
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          );

    return TvScaffold(
      title: appLocalizations.server,
      subtitle: group == null
          ? null
          : '${group.name}  ·  ${group.all.length}  ·  ${_sortText(sortType, appLocalizations)}',
      actions: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          TvButton(
            glyph: AppGlyphs.sort,
            circular: true,
            size: metrics.headerHeight,
            semanticLabel: appLocalizations.sort,
            scrollIntoView: false,
            onPressed: () {
              final next = ProxiesSortType.values[
                (sortType.index + 1) % ProxiesSortType.values.length
              ];
              ref
                  .read(proxiesStyleSettingProvider.notifier)
                  .update((state) => state.copyWith(sortType: next));
            },
          ),
          TvButton(
            glyph: AppGlyphs.bolt,
            circular: true,
            size: metrics.headerHeight,
            loading: isTesting,
            semanticLabel: appLocalizations.delayTest,
            scrollIntoView: false,
            onPressed: group == null ? null : () => _testDelays(group),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
          child: content,
        ),
      ),
    );
  }

  String _sortText(ProxiesSortType sort, AppLocalizations l) => switch (sort) {
    ProxiesSortType.none => l.defaultText,
    ProxiesSortType.delay => l.delay,
    ProxiesSortType.name => l.name,
  };
}

class _GroupBar extends StatelessWidget {
  const _GroupBar({
    required this.groups,
    required this.selectedName,
    required this.chipKeyOf,
    required this.onSelected,
    required this.onOpenAll,
  });

  final List<Group> groups;
  final String? selectedName;
  final GlobalKey Function(String name) chipKeyOf;
  final ValueChanged<Group> onSelected;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    final metrics = TvMetrics.of(context);
    final tokens = TvThemeTokens.of(context);
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: metrics.chipHeight + 10,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  for (final (index, group) in groups.indexed) ...[
                    if (index > 0) const SizedBox(width: 10),
                    _GroupChip(
                      key: chipKeyOf(group.name),
                      name: group.name,
                      selected: group.name == selectedName,
                      onPressed: () => onSelected(group),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (groups.length > 3) ...[
          const SizedBox(width: 12),
          TvButton(
            glyph: AppGlyphs.chevronDown,
            circular: true,
            size: metrics.chipHeight,
            color: tokens.cardBackground,
            semanticLabel: context.appLocalizations.proxyGroup,
            scrollIntoView: false,
            onPressed: onOpenAll,
          ),
        ],
      ],
    );
  }
}

class _GroupChip extends StatelessWidget {
  const _GroupChip({
    super.key,
    required this.name,
    required this.selected,
    required this.onPressed,
  });

  final String name;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final metrics = TvMetrics.of(context);
    final tokens = TvThemeTokens.of(context);
    final colorScheme = tokens.colorScheme;
    final foreground = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return TvFocusable(
      shape: AppShape.full,
      selected: selected,
      color: selected ? colorScheme.primary : tokens.cardBackground,
      focusedColor: selected
          ? colorScheme.primary
          : tokens.focusedSurfaceColor,
      height: metrics.chipHeight,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      semanticLabel: name,
      onPressed: onPressed,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TvTypography.badge(context).copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}

class _ServerRow extends ConsumerWidget {
  const _ServerRow({
    required this.group,
    required this.proxy,
    required this.selected,
    required this.focusNode,
    required this.onPressed,
    required this.onLongPress,
  });

  final Group group;
  final Proxy proxy;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final tokens = TvThemeTokens.of(context);
    final colorScheme = tokens.colorScheme;
    final delay = ref.watch(
      delayProvider(proxyName: proxy.name, testUrl: group.testUrl),
    );
    final phase = ref.watch(
      delayTestPhaseProvider(
        proxyName: proxy.name,
        testUrl: group.testUrl,
        groupName: group.name,
      ),
    );

    final Widget? delayTrailing;
    if (phase == DelayTestPhase.running) {
      delayTrailing = CommonCircleLoading(
        size: 22,
        color: colorScheme.primary,
      );
    } else {
      final (label, color) = switch (delay) {
        null => ('—', colorScheme.onSurfaceVariant),
        final failed when failed <= 0 => (
          delayFailureText(failed, appLocalizations),
          colorScheme.error,
        ),
        final measured => ('$measured ms', colorScheme.delayColor(measured)!),
      };
      delayTrailing = TvStatusBadge(
        label: label,
        color: delay == null
            ? tokens.insetBackground
            : color.withValues(alpha: 0.16),
        foregroundColor: color,
      );
    }

    return TvListRow(
      compact: true,
      glyph: AppGlyphs.proxies,
      title: proxy.name,
      subtitle: proxy.type,
      selected: selected,
      preferred: proxy.name == group.fixed,
      showChevron: false,
      focusNode: focusNode,
      trailing: delayTrailing,
      onPressed: onPressed,
      onLongPress: onLongPress,
    );
  }
}
