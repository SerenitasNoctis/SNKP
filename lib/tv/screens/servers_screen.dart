import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ServersScreen extends ConsumerStatefulWidget {
  const ServersScreen({super.key});

  @override
  ConsumerState<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends ConsumerState<ServersScreen> {
  final FocusNode _targetFocus = FocusNode(debugLabel: 'tv_servers_target');

  @override
  void dispose() {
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

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final groups = ref.watch(groupsProvider);
    final profile = ref.watch(currentProfileProvider);
    final selectedByGroup = {
      for (final group in groups)
        group.name: ref.watch(selectedProxyNameProvider(group.name)),
    };
    final items = <({Group group, Proxy proxy})>[
      for (final group in groups)
        for (final proxy in group.all) (group: group, proxy: proxy),
    ];
    final currentGroupName = profile?.currentGroupName;
    final namedGroup = groups.getGroup(currentGroupName ?? '');
    final focusGroup = namedGroup != null && namedGroup.all.isNotEmpty
        ? namedGroup
        : (groups.isEmpty
              ? null
              : groups.firstWhere(
                  (group) => group.all.isNotEmpty,
                  orElse: () => groups.first,
                ));
    final focusSelected = focusGroup == null
        ? null
        : selectedByGroup[focusGroup.name];
    final targetGroupName = focusGroup?.name;
    final targetProxyName = focusGroup == null || focusGroup.all.isEmpty
        ? null
        : ((focusSelected ?? '').isNotEmpty
              ? focusSelected
              : focusGroup.all.first.name);
    final content = items.isEmpty
        ? Center(
            child: Text(
              appLocalizations.nullTip(appLocalizations.proxies),
              textAlign: TextAlign.center,
              style: AppTextStyle.title3.of(context).copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : ListView.separated(
            padding: const EdgeInsets.only(bottom: tvGap),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = items[index];
              final isTarget =
                  item.group.name == targetGroupName &&
                  item.proxy.name == targetProxyName;
              return _ServerRow(
                group: item.group,
                proxy: item.proxy,
                selected:
                    item.proxy.name == selectedByGroup[item.group.name],
                focusNode: isTarget ? _targetFocus : null,
                onPressed: () => _select(item.group, item.proxy),
              );
            },
          );
    return TvScaffold(
      title: appLocalizations.server,
      child: items.isEmpty
          ? content
          : TvFocusScope(focusNode: _targetFocus, child: content),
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
      subtitle: group.name,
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
