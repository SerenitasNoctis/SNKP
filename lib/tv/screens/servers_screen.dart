import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_focusable.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _rowGap = 12.0;
const _chipHeight = 64.0;
const _chipBarHeight = _chipHeight + 8.0;
const _chipGap = 12.0;
const _chipPadding = 28.0;
const _chipMaxWidth = 360.0;

class ServersScreen extends ConsumerStatefulWidget {
  const ServersScreen({super.key});

  @override
  ConsumerState<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends ConsumerState<ServersScreen> {
  final FocusNode _targetFocus = FocusNode(debugLabel: 'tv_servers_target');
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
    _targetFocus.dispose();
    super.dispose();
  }

  void _select(Group group, Proxy proxy) {
    final action = ref.read(proxiesActionProvider.notifier);
    unawaited(
      action
          .changeProxy(groupName: group.name, proxyName: proxy.name)
          .whenComplete(action.updateGroupsDebounce),
    );
    Navigator.of(context).pop();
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
          .delayTest(group.all, group.testUrl),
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

  void _scheduleLayout(String? groupName, int targetIndex) {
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
    if (!_revealed && targetIndex >= 0) {
      _revealed = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focusInitial(targetIndex),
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

  void _focusInitial(int index) {
    if (!mounted) {
      return;
    }
    _scrollToIndex(index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_targetFocus.canRequestFocus) {
        _targetFocus.requestFocus();
      }
    });
  }

  void _scrollToIndex(int index) {
    if (!_listController.hasClients) {
      return;
    }
    final position = _listController.position;
    final target = index * (tvRowHeight + _rowGap);
    final visibleEnd = position.pixels + position.viewportDimension;
    if (target >= position.pixels && target + tvRowHeight <= visibleEnd) {
      return;
    }
    _listController.jumpTo(
      target.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final groups = ref.watch(groupsProvider);
    final profile = ref.watch(currentProfileProvider);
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
    _scheduleLayout(group?.name, targetIndex);
    final emptyTip = Center(
      child: Text(
        appLocalizations.nullTip(appLocalizations.proxies),
        textAlign: TextAlign.center,
        style: AppTextStyle.title3.of(context).copyWith(
          color: context.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    final content = groups.isEmpty
        ? emptyTip
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GroupBar(
                groups: groups,
                selectedName: group?.name,
                chipKeyOf: _chipKeyOf,
                onSelected: _selectGroup,
              ),
              const SizedBox(height: tvGap),
              Expanded(
                child: proxies.isEmpty
                    ? emptyTip
                    : TvFocusScope(
                        focusNode: _targetFocus,
                        child: SingleChildScrollView(
                          controller: _listController,
                          // A scroll view over an eager column lays out every
                          // row, so focus can reach the last one and the list
                          // scrolls as the selection moves down.
                          padding: const EdgeInsets.only(bottom: tvGap),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final proxy in proxies)
                                Padding(
                                  padding:
                                      const EdgeInsets.only(bottom: _rowGap),
                                  child: _ServerRow(
                                    group: group!,
                                    proxy: proxy,
                                    selected: proxy.name == selectedName,
                                    focusNode: proxy.name == targetName
                                        ? _targetFocus
                                        : null,
                                    onPressed: () => _select(group, proxy),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          );
    final isTesting = ref.watch(
      delayTestingGroupsProvider.select(
        (state) => state.contains(group?.name ?? ''),
      ),
    );
    return TvScaffold(
      title: appLocalizations.server,
      actions: TvButton(
        glyph: AppGlyphs.bolt,
        circular: true,
        size: 64,
        loading: isTesting,
        semanticLabel: appLocalizations.delayTest,
        onPressed: () => _testDelays(group),
      ),
      child: content,
    );
  }
}

class _GroupBar extends StatelessWidget {
  const _GroupBar({
    required this.groups,
    required this.selectedName,
    required this.chipKeyOf,
    required this.onSelected,
  });

  final List<Group> groups;
  final String? selectedName;
  final GlobalKey Function(String name) chipKeyOf;
  final ValueChanged<Group> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _chipBarHeight,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            for (final (index, group) in groups.indexed) ...[
              if (index > 0) const SizedBox(width: _chipGap),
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
    final colorScheme = context.colorScheme;
    final foreground = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return TvFocusable(
      shape: AppShape.full,
      color: selected ? colorScheme.primary : null,
      height: _chipHeight,
      padding: const EdgeInsets.symmetric(horizontal: _chipPadding),
      semanticLabel: name,
      onPressed: onPressed,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _chipMaxWidth),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.title3.of(context).copyWith(color: foreground),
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
  });

  final Group group;
  final Proxy proxy;
  final bool selected;
  final FocusNode? focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final delay = ref.watch(
      delayProvider(proxyName: proxy.name, testUrl: group.testUrl),
    );
    final (value, valueColor) = switch (delay) {
      null => ('—', colorScheme.onSurfaceVariant),
      final failed when failed <= 0 => (
        delayFailureText(failed, appLocalizations),
        colorScheme.error,
      ),
      final measured => ('$measured ms', colorScheme.delayColor(measured)),
    };
    return TvListRow(
      glyph: AppGlyphs.proxies,
      title: proxy.name,
      subtitle: proxy.type,
      value: value,
      valueColor: valueColor,
      selected: selected,
      preferred: proxy.name == group.fixed,
      showChevron: false,
      focusNode: focusNode,
      onPressed: onPressed,
    );
  }
}
