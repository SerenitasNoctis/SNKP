import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class LogsScreen extends ConsumerStatefulWidget {
  const LogsScreen({super.key});

  @override
  ConsumerState<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends ConsumerState<LogsScreen> {
  static const _maxShownLogs = 120;

  final TvFocusMemory _rowMemory = TvFocusMemory();
  LogLevel? _levelFilter;

  @override
  void dispose() {
    _rowMemory.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final metrics = TvMetrics.of(context);
    final tokens = TvThemeTokens.of(context);
    final openLogs = ref.watch(
      appSettingProvider.select((state) => state.openLogs),
    );
    final allLogs = ref.watch(logsProvider).list;
    final filtered = [
      for (final log in allLogs.reversed)
        if (_levelFilter == null || log.logLevel == _levelFilter) log,
    ].take(_maxShownLogs).toList();

    final keys = <String>[
      for (var i = 0; i < filtered.length; i++)
        '${filtered[i].dateTime}_${filtered[i].payload.hashCode}_$i',
    ];
    _rowMemory.prune(keys.toSet());

    return TvScaffold(
      title: appLocalizations.logs,
      subtitle: openLogs
          ? '${filtered.length}${_levelFilter == null ? '' : '  ·  ${_levelFilter!.name.toUpperCase()}'}'
          : appLocalizations.disabled,
      actions: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          TvButton(
            glyph: openLogs ? AppGlyphs.toggleOn : AppGlyphs.toggle,
            label: openLogs ? appLocalizations.enabled : appLocalizations.disabled,
            filled: openLogs,
            color: openLogs ? null : tokens.cardBackground,
            scrollIntoView: false,
            onPressed: () => ref
                .read(appSettingProvider.notifier)
                .update((state) => state.copyWith(openLogs: !state.openLogs)),
          ),
          TvButton(
            glyph: AppGlyphs.clearAll,
            circular: true,
            size: metrics.headerHeight,
            enabled: allLogs.isNotEmpty,
            semanticLabel: appLocalizations.delete,
            scrollIntoView: false,
            onPressed: allLogs.isEmpty
                ? null
                : () => ref.read(logsProvider.notifier).value = FixedList(
                    maxLogsLength,
                  ),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LevelFilterStrip(
                selected: _levelFilter,
                onSelected: (level) => setState(() => _levelFilter = level),
              ),
              SizedBox(height: metrics.gap * 0.75),
              Expanded(
                child: filtered.isEmpty
                    ? TvStatePanel(
                        glyph: AppGlyphs.logs,
                        title: appLocalizations.nullTip(appLocalizations.logs),
                        description:
                            openLogs ? null : appLocalizations.logcatDesc,
                      )
                    : TvFocusScope(
                        focusNode: _rowMemory.nodeFor(keys.first),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(bottom: tvGap),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < filtered.length; i++) ...[
                                if (i > 0) const SizedBox(height: 10),
                                _LogRow(
                                  log: filtered[i],
                                  focusNode: _rowMemory.nodeFor(keys[i]),
                                  onPressed: () => showTvDialog<void>(
                                    context: context,
                                    title: '${filtered[i].logLevel.name.toUpperCase()}  ·  ${filtered[i].dateTime}',
                                    message: filtered[i].payload,
                                    actions: [
                                      TvDialogAction(
                                        glyph: AppGlyphs.close,
                                        label: appLocalizations.close,
                                        filled: true,
                                        autofocus: true,
                                        onPressed: () =>
                                            Navigator.of(context).pop(),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelFilterStrip extends StatelessWidget {
  const _LevelFilterStrip({
    required this.selected,
    required this.onSelected,
  });

  final LogLevel? selected;
  final ValueChanged<LogLevel?> onSelected;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final options = <LogLevel?>[
      null,
      LogLevel.info,
      LogLevel.warning,
      LogLevel.error,
      LogLevel.debug,
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            _FilterChip(
              label: options[i]?.name.toUpperCase() ?? appLocalizations.defaultText,
              selected: options[i] == selected,
              onPressed: () => onSelected(options[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final colorScheme = tokens.colorScheme;
    final fg = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return TvFocusable(
      shape: AppShape.full,
      selected: selected,
      color: selected ? colorScheme.primary : tokens.cardBackground,
      focusedColor: selected
          ? colorScheme.primary
          : tokens.focusedSurfaceColor,
      height: metrics.chipHeight,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      onPressed: onPressed,
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TvTypography.badge(context).copyWith(color: fg),
        ),
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.log,
    required this.focusNode,
    required this.onPressed,
  });

  final Log log;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final colorScheme = tokens.colorScheme;
    final (badgeBg, badgeFg) = switch (log.logLevel) {
      LogLevel.error => (
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
      ),
      LogLevel.warning => (
        colorScheme.warningContainer,
        colorScheme.onWarningContainer,
      ),
      _ => (tokens.insetBackground, colorScheme.onSurfaceVariant),
    };
    final parsed = LogPayload.parse(log.payload);
    final title = parsed.route?.destination ?? parsed.message;
    final subtitle = parsed.route != null
        ? '${parsed.route!.rule} → ${parsed.route!.proxy}  ·  ${log.dateTime}'
        : '${log.dateTime}${parsed.tag.isEmpty ? '' : '  ·  ${parsed.tag}'}';

    return TvListRow(
      compact: true,
      glyph: AppGlyphs.logs,
      focusNode: focusNode,
      title: title,
      subtitle: subtitle,
      showChevron: false,
      trailing: TvStatusBadge(
        label: log.logLevel.name.toUpperCase(),
        color: badgeBg,
        foregroundColor: badgeFg,
      ),
      onPressed: onPressed,
    );
  }
}
