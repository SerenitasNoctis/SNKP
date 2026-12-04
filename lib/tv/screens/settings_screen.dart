import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_card.dart';
import 'package:fl_clash/tv/widgets/tv_dialogs.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_focusable.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/about.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'access_screen.dart';
import 'connections_screen.dart';
import 'language_screen.dart';
import 'logs_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TvFocusMemory _focusMemory = TvFocusMemory();
  final FocusNode _modeFocus = FocusNode(debugLabel: 'tv_settings_mode');

  @override
  void dispose() {
    _modeFocus.dispose();
    _focusMemory.dispose();
    super.dispose();
  }

  Future<void> _push(String key, Widget screen) async {
    _focusMemory.markFocused(key);
    await Navigator.of(context).push<void>(
      CommonRoute<void>(builder: (_) => screen),
    );
    if (!mounted) {
      return;
    }
    final restore = _focusMemory.nodeFor(key);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && restore.canRequestFocus) {
        restore.requestFocus();
      }
    });
  }

  Future<void> _pickThemeMode(ThemeMode current) async {
    final appLocalizations = context.appLocalizations;
    _focusMemory.markFocused('theme_mode');
    await showTvMenuDialog(
      context: context,
      title: appLocalizations.themeMode,
      options: [
        TvMenuOption(
          glyph: AppGlyphs.sun,
          label: appLocalizations.auto,
          selected: current == ThemeMode.system,
          onSelected: () => _setThemeMode(ThemeMode.system),
        ),
        TvMenuOption(
          glyph: AppGlyphs.sun,
          label: appLocalizations.light,
          selected: current == ThemeMode.light,
          onSelected: () => _setThemeMode(ThemeMode.light),
        ),
        TvMenuOption(
          glyph: AppGlyphs.pureBlack,
          label: appLocalizations.dark,
          selected: current == ThemeMode.dark,
          onSelected: () => _setThemeMode(ThemeMode.dark),
        ),
      ],
    );
    if (!mounted) {
      return;
    }
    final restore = _focusMemory.nodeFor('theme_mode');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && restore.canRequestFocus) {
        restore.requestFocus();
      }
    });
  }

  void _setThemeMode(ThemeMode mode) {
    ref
        .read(themeSettingProvider.notifier)
        .update((state) => state.copyWith(themeMode: mode));
  }

  Future<void> _pickLogLevel(LogLevel current) async {
    final appLocalizations = context.appLocalizations;
    _focusMemory.markFocused('log_level');
    await showTvMenuDialog(
      context: context,
      title: appLocalizations.logLevel,
      options: [
        for (final level in LogLevel.values)
          TvMenuOption(
            glyph: AppGlyphs.logs,
            label: level.name.toUpperCase(),
            selected: level == current,
            onSelected: () => ref
                .read(patchClashConfigProvider.notifier)
                .update((state) => state.copyWith(logLevel: level)),
          ),
      ],
    );
    if (!mounted) {
      return;
    }
    final restore = _focusMemory.nodeFor('log_level');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && restore.canRequestFocus) {
        restore.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final metrics = TvMetrics.of(context);
    final tunEnabled = ref.watch(
      patchClashConfigProvider.select((state) => state.tun.enable),
    );
    final allowLan = ref.watch(
      patchClashConfigProvider.select((state) => state.allowLan),
    );
    final logLevel = ref.watch(
      patchClashConfigProvider.select((state) => state.logLevel),
    );
    final ipv6 = ref.watch(
      vpnSettingProvider.select((state) => state.ipv6),
    );
    final allowBypass = ref.watch(
      vpnSettingProvider.select((state) => state.allowBypass),
    );
    final locale = ref.watch(
      appSettingProvider.select((state) => state.locale),
    );
    final autoRun = ref.watch(
      appSettingProvider.select((state) => state.autoRun),
    );
    final openLogs = ref.watch(
      appSettingProvider.select((state) => state.openLogs),
    );
    final themeMode = ref.watch(
      themeSettingProvider.select((state) => state.themeMode),
    );
    final currentLocale = getLocaleForString(locale);
    final themeLabel = switch (themeMode) {
      ThemeMode.system => appLocalizations.auto,
      ThemeMode.light => appLocalizations.light,
      ThemeMode.dark => appLocalizations.dark,
    };

    return TvScaffold(
      title: appLocalizations.settings,
      child: TvFocusScope(
        focusNode: _modeFocus,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: tvGap),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ModeCard(firstFocusNode: _modeFocus),
                  SizedBox(height: metrics.gap),
                  _SectionLabel(appLocalizations.network),
                  const SizedBox(height: 10),
                  TvRowGroup(
                    children: [
                      TvListRow(
                        glyph: AppGlyphs.vpn,
                        title: appLocalizations.tun,
                        color: Colors.transparent,
                        showChevron: false,
                        focusNode: _focusMemory.nodeFor('tun'),
                        trailing: ExcludeFocus(
                          child: IgnorePointer(
                            child: CommonSwitch(
                              value: tunEnabled,
                              onChanged: (_) {},
                            ),
                          ),
                        ),
                        onPressed: () => ref
                            .read(patchClashConfigProvider.notifier)
                            .update(
                              (state) => state.copyWith.tun(
                                enable: !state.tun.enable,
                              ),
                            ),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.wifi,
                        title: appLocalizations.allowLan,
                        color: Colors.transparent,
                        showChevron: false,
                        focusNode: _focusMemory.nodeFor('allow_lan'),
                        trailing: ExcludeFocus(
                          child: IgnorePointer(
                            child: CommonSwitch(
                              value: allowLan,
                              onChanged: (_) {},
                            ),
                          ),
                        ),
                        onPressed: () => ref
                            .read(patchClashConfigProvider.notifier)
                            .update(
                              (state) => state.copyWith(
                                allowLan: !state.allowLan,
                              ),
                            ),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.proxies,
                        title: 'IPv6',
                        color: Colors.transparent,
                        showChevron: false,
                        focusNode: _focusMemory.nodeFor('ipv6'),
                        trailing: ExcludeFocus(
                          child: IgnorePointer(
                            child: CommonSwitch(
                              value: ipv6,
                              onChanged: (_) {},
                            ),
                          ),
                        ),
                        onPressed: () => ref
                            .read(vpnSettingProvider.notifier)
                            .update(
                              (state) => state.copyWith(ipv6: !state.ipv6),
                            ),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.shuffle,
                        title: appLocalizations.allowBypass,
                        color: Colors.transparent,
                        showChevron: false,
                        focusNode: _focusMemory.nodeFor('allow_bypass'),
                        trailing: ExcludeFocus(
                          child: IgnorePointer(
                            child: CommonSwitch(
                              value: allowBypass,
                              onChanged: (_) {},
                            ),
                          ),
                        ),
                        onPressed: () => ref
                            .read(vpnSettingProvider.notifier)
                            .update(
                              (state) => state.copyWith(
                                allowBypass: !state.allowBypass,
                              ),
                            ),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.appsList,
                        title: appLocalizations.accessControl,
                        color: Colors.transparent,
                        focusNode: _focusMemory.nodeFor('access'),
                        onPressed: () =>
                            _push('access', const AccessScreen()),
                      ),
                    ],
                  ),
                  SizedBox(height: metrics.gap),
                  _SectionLabel(appLocalizations.general),
                  const SizedBox(height: 10),
                  TvRowGroup(
                    children: [
                      TvListRow(
                        glyph: AppGlyphs.bolt,
                        title: appLocalizations.autoRun,
                        subtitle: appLocalizations.autoRunDesc,
                        color: Colors.transparent,
                        showChevron: false,
                        focusNode: _focusMemory.nodeFor('auto_run'),
                        trailing: ExcludeFocus(
                          child: IgnorePointer(
                            child: CommonSwitch(
                              value: autoRun,
                              onChanged: (_) {},
                            ),
                          ),
                        ),
                        onPressed: () => ref
                            .read(appSettingProvider.notifier)
                            .update(
                              (state) =>
                                  state.copyWith(autoRun: !state.autoRun),
                            ),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.language,
                        title: appLocalizations.language,
                        value:
                            currentLocale?.label ?? appLocalizations.defaultText,
                        color: Colors.transparent,
                        focusNode: _focusMemory.nodeFor('language'),
                        onPressed: () =>
                            _push('language', const LanguageScreen()),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.sun,
                        title: appLocalizations.themeMode,
                        value: themeLabel,
                        color: Colors.transparent,
                        focusNode: _focusMemory.nodeFor('theme_mode'),
                        onPressed: () => _pickThemeMode(themeMode),
                      ),
                    ],
                  ),
                  SizedBox(height: metrics.gap),
                  _SectionLabel(appLocalizations.logsAndDiagnostics),
                  const SizedBox(height: 10),
                  TvRowGroup(
                    children: [
                      TvListRow(
                        glyph: AppGlyphs.connections,
                        title: appLocalizations.liveConnections,
                        color: Colors.transparent,
                        focusNode: _focusMemory.nodeFor('connections'),
                        onPressed: () =>
                            _push('connections', const ConnectionsScreen()),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.logs,
                        title: appLocalizations.logs,
                        value: openLogs
                            ? appLocalizations.enabled
                            : appLocalizations.disabled,
                        color: Colors.transparent,
                        focusNode: _focusMemory.nodeFor('logs'),
                        onPressed: () => _push('logs', const LogsScreen()),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.sliders,
                        title: appLocalizations.logLevel,
                        value: logLevel.name.toUpperCase(),
                        color: Colors.transparent,
                        focusNode: _focusMemory.nodeFor('log_level'),
                        onPressed: () => _pickLogLevel(logLevel),
                      ),
                      TvListRow(
                        glyph: AppGlyphs.info,
                        title: appLocalizations.about,
                        color: Colors.transparent,
                        focusNode: _focusMemory.nodeFor('about'),
                        onPressed: () => _push('about', const AboutView()),
                      ),
                    ],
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TvTypography.sectionTitle(context),
      ),
    );
  }
}

class _ModeCard extends ConsumerWidget {
  const _ModeCard({required this.firstFocusNode});

  final FocusNode firstFocusNode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final colorScheme = tokens.colorScheme;
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    return TvCard(
      padding: EdgeInsets.all(metrics.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlyphIcon(
                AppGlyphs.rules,
                size: 26,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Text(
                appLocalizations.outboundMode,
                style: TvTypography.cardTitle(
                  context,
                  compact: metrics.isCompact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (index, item) in Mode.values.indexed) ...[
                if (index > 0) const SizedBox(width: 12),
                Expanded(
                  child: _TvModeOption(
                    mode: item,
                    selected: item == mode,
                    focusNode: index == 0 ? firstFocusNode : null,
                    onPressed: () {
                      if (item != mode) {
                        ref
                            .read(setupActionProvider.notifier)
                            .changeMode(item);
                      }
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _TvModeOption extends StatelessWidget {
  const _TvModeOption({
    required this.mode,
    required this.selected,
    required this.onPressed,
    this.focusNode,
  });

  final Mode mode;
  final bool selected;
  final VoidCallback onPressed;
  final FocusNode? focusNode;

  Glyph get _glyph => switch (mode) {
    Mode.rule => AppGlyphs.rules,
    Mode.global => AppGlyphs.proxies,
    Mode.direct => AppGlyphs.target,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final colorScheme = tokens.colorScheme;
    final fg = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return TvFocusable(
      focusNode: focusNode,
      selected: selected,
      color: selected ? colorScheme.primary : tokens.blockBackground,
      focusedColor: selected
          ? colorScheme.primary
          : tokens.focusedSurfaceColor,
      shape: AppShape.xl,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      semanticLabel: mode.label,
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 10,
        children: [
          GlyphIcon(
            _glyph,
            size: 22,
            fill: selected ? 1 : 0,
            color: fg,
          ),
          Flexible(
            child: Text(
              mode.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TvTypography.rowTitle(
                context,
                compact: true,
              ).copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
