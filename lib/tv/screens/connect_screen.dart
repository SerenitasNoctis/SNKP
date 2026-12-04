import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/theme/tv_theme.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_card.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_focusable.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'connections_screen.dart';
import 'logs_screen.dart';
import 'profiles_screen.dart';
import 'servers_screen.dart';
import 'settings_screen.dart';

enum TvVpnStatus { disconnected, connecting, connected, error }

class ConnectScreen extends ConsumerStatefulWidget {
  const ConnectScreen({super.key});

  @override
  ConsumerState<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends ConsumerState<ConnectScreen> {
  static const _startErrorDelay = Duration(seconds: 2);
  static const _toggleHoldDuration = Duration(milliseconds: 500);

  final FocusNode _connectFocus = FocusNode(debugLabel: 'tv_connect');
  final FocusNode _settingsTopFocus = FocusNode(debugLabel: 'tv_home_settings');
  final FocusNode _settingsBottomFocus = FocusNode(
    debugLabel: 'tv_home_bottom_settings',
  );
  Timer? _startErrorTimer;
  Timer? _toggleLockTimer;
  var _showStartError = false;
  var _togglePending = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(isStartProvider, (prev, next) {
      _syncStartError();
      if (prev != next) {
        _releaseToggleLock();
      }
    });
    ref.listenManual(coreStatusProvider, (prev, next) {
      _syncStartError();
      if (prev != next && next != CoreStatus.connecting) {
        _releaseToggleLock();
      }
    });
    _syncStartError();
  }

  @override
  void dispose() {
    _startErrorTimer?.cancel();
    _toggleLockTimer?.cancel();
    _connectFocus.dispose();
    _settingsTopFocus.dispose();
    _settingsBottomFocus.dispose();
    super.dispose();
  }

  void _releaseToggleLock() {
    _toggleLockTimer?.cancel();
    _toggleLockTimer = null;
    if (_togglePending && mounted) {
      setState(() => _togglePending = false);
    }
  }

  void _syncStartError() {
    final waiting =
        ref.read(isStartProvider) &&
        ref.read(coreStatusProvider) == CoreStatus.disconnected;
    if (!waiting) {
      _startErrorTimer?.cancel();
      _startErrorTimer = null;
      if (_showStartError && mounted) {
        setState(() => _showStartError = false);
      }
      return;
    }
    _startErrorTimer ??= Timer(_startErrorDelay, () {
      if (!mounted) {
        return;
      }
      setState(() => _showStartError = true);
    });
  }

  void _push(Widget screen) {
    unawaited(
      Navigator.of(
        context,
      ).push<void>(CommonRoute<void>(builder: (_) => screen)),
    );
  }

  void _toggle(TvVpnStatus status) {
    if (_togglePending || status == TvVpnStatus.connecting) {
      return;
    }
    setState(() => _togglePending = true);
    _toggleLockTimer?.cancel();
    _toggleLockTimer = Timer(_toggleHoldDuration, () {
      if (mounted) {
        setState(() => _togglePending = false);
      }
    });
    ref.read(commonActionProvider.notifier).toggleRunning();
  }

  void _changeMode(Mode mode) {
    if (ref.read(patchClashConfigProvider).mode == mode) {
      return;
    }
    ref.read(setupActionProvider.notifier).changeMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final colorScheme = tokens.colorScheme;

    final isStart = ref.watch(isStartProvider);
    final coreStatus = ref.watch(coreStatusProvider);
    final suspended = isStart && ref.watch(suspendProvider);
    final profile = ref.watch(currentProfileProvider);
    final groups = ref.watch(groupsProvider);
    final selectedMap = ref.watch(selectedMapProvider);
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final tunEnabled = ref.watch(
      patchClashConfigProvider.select((state) => state.tun.enable),
    );

    final status = switch ((isStart, coreStatus)) {
      (true, CoreStatus.connected) => TvVpnStatus.connected,
      (true, CoreStatus.disconnected) when _showStartError => TvVpnStatus.error,
      (true, CoreStatus.disconnected) => TvVpnStatus.connecting,
      (_, CoreStatus.connecting) => TvVpnStatus.connecting,
      _ => TvVpnStatus.disconnected,
    };

    final isTransitioning =
        _togglePending || status == TvVpnStatus.connecting;

    final group =
        groups.getGroup(profile?.currentGroupName ?? '') ??
        (groups.isEmpty ? null : groups.first);
    final selectedName = group == null
        ? ''
        : group.getCurrentSelectedName(selectedMap[group.name] ?? '');

    final statusLabel = switch (status) {
      TvVpnStatus.connected =>
        suspended ? appLocalizations.suspended : appLocalizations.connected,
      TvVpnStatus.connecting => appLocalizations.connecting,
      TvVpnStatus.disconnected => appLocalizations.disconnected,
      TvVpnStatus.error => appLocalizations.error,
    };

    final statusAccent = switch (status) {
      TvVpnStatus.connected =>
        suspended ? colorScheme.warning : colorScheme.success,
      TvVpnStatus.connecting => colorScheme.primary,
      TvVpnStatus.disconnected => colorScheme.error,
      TvVpnStatus.error => colorScheme.error,
    };

    final buttonLabel = switch (status) {
      TvVpnStatus.disconnected when _togglePending => appLocalizations.connecting,
      TvVpnStatus.disconnected => appLocalizations.turnOn,
      TvVpnStatus.connecting => appLocalizations.connecting,
      TvVpnStatus.connected || TvVpnStatus.error => appLocalizations.turnOff,
    };

    final (buttonColor, buttonForeground, ringColor) = switch (status) {
      TvVpnStatus.connected => (
        colorScheme.success,
        Colors.white,
        colorScheme.primary,
      ),
      TvVpnStatus.error => (
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
        colorScheme.error,
      ),
      TvVpnStatus.connecting => (
        colorScheme.primary,
        colorScheme.onPrimary,
        colorScheme.primary,
      ),
      TvVpnStatus.disconnected => (
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
        colorScheme.primary,
      ),
    };

    final hasProfile = profile != null;

    return CommonPopScope(
      onPop: (_) async {
        await system.back();
        return false;
      },
      child: TvScaffold(
        child: TvFocusScope(
          focusNode: _connectFocus,
          shouldRequest: () => ModalRoute.of(context)?.isCurrent ?? true,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 900;
                  final hero = _HeroPowerCard(
                    status: status,
                    isTransitioning: isTransitioning,
                    statusLabel: statusLabel,
                    statusAccent: statusAccent,
                    buttonLabel: buttonLabel,
                    buttonColor: buttonColor,
                    buttonForeground: buttonForeground,
                    ringColor: ringColor,
                    isStart: isStart,
                    hasProfile: hasProfile,
                    tunEnabled: tunEnabled,
                    focusNode: _connectFocus,
                    onToggle: () => _toggle(status),
                  );

                  final quickControls = _QuickControlsColumn(
                    profileName: profile?.realLabel ?? '—',
                    hasProfile: hasProfile,
                    serverName: selectedName.isEmpty ? '—' : selectedName,
                    groupName: group?.name,
                    preferred: group?.isPinned ?? false,
                    mode: mode,
                    settingsFocusNode: _settingsBottomFocus,
                    onOpenProfiles: () => _push(const ProfilesScreen()),
                    onOpenServers: () => _push(const ServersScreen()),
                    onChangeMode: _changeMode,
                    onOpenConnections: () => _push(const ConnectionsScreen()),
                    onOpenLogs: () => _push(const LogsScreen()),
                    onOpenSettings: () => _push(const SettingsScreen()),
                  );

                  final topBar = _TvHomeTopBar(
                    mode: mode,
                    tunEnabled: tunEnabled,
                    isStart: isStart,
                    statusLabel: statusLabel,
                    statusAccent: statusAccent,
                    settingsFocusNode: _settingsTopFocus,
                    onOpenSettings: () => _push(const SettingsScreen()),
                  );

                  final content = FocusTraversalGroup(
                    policy: _ConnectTraversalPolicy(
                      connectNode: _connectFocus,
                      topSettingsNode: _settingsTopFocus,
                      bottomSettingsNode: _settingsBottomFocus,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        topBar,
                        SizedBox(height: metrics.gap),
                        if (wide)
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(flex: 5, child: hero),
                                SizedBox(width: metrics.gap),
                                Expanded(flex: 7, child: quickControls),
                              ],
                            ),
                          )
                        else ...[
                          hero,
                          SizedBox(height: metrics.gap),
                          quickControls,
                        ],
                      ],
                    ),
                  );

                  return wide
                      ? content
                      : SingleChildScrollView(child: content);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TvHomeTopBar extends StatelessWidget {
  const _TvHomeTopBar({
    required this.mode,
    required this.tunEnabled,
    required this.isStart,
    required this.statusLabel,
    required this.statusAccent,
    required this.settingsFocusNode,
    required this.onOpenSettings,
  });

  final Mode mode;
  final bool tunEnabled;
  final bool isStart;
  final String statusLabel;
  final Color statusAccent;
  final FocusNode settingsFocusNode;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final metrics = TvMetrics.of(context);
    final appLocalizations = context.appLocalizations;
    return Row(
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(
            color: tokens.cardBackground,
            shape: AppShape.lg.copyWith(
              side: BorderSide(color: tokens.cardBorder, width: 1),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Image.asset(
              'assets/images/icon.png',
              width: metrics.isCompact ? 28 : 34,
              height: metrics.isCompact ? 28 : 34,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                appDisplayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TvTypography.pageTitle(
                  context,
                  compact: metrics.isCompact,
                ),
              ),
              Text(
                '${appLocalizations.mode}: ${mode.label}'
                '${tunEnabled ? '  ·  TUN' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TvTypography.caption(context),
              ),
            ],
          ),
        ),
        TvStatusBadge(
          label: statusLabel,
          color: statusAccent.withValues(alpha: 0.18),
          foregroundColor: statusAccent,
          dot: isStart,
        ),
        const SizedBox(width: 12),
        TvButton(
          focusNode: settingsFocusNode,
          glyph: AppGlyphs.settings,
          label: metrics.isCompact ? null : appLocalizations.settings,
          circular: metrics.isCompact,
          size: metrics.headerHeight,
          semanticLabel: appLocalizations.settings,
          scrollIntoView: false,
          onPressed: onOpenSettings,
        ),
      ],
    );
  }
}

class _HeroPowerCard extends StatelessWidget {
  const _HeroPowerCard({
    required this.status,
    required this.isTransitioning,
    required this.statusLabel,
    required this.statusAccent,
    required this.buttonLabel,
    required this.buttonColor,
    required this.buttonForeground,
    required this.ringColor,
    required this.isStart,
    required this.hasProfile,
    required this.tunEnabled,
    required this.focusNode,
    required this.onToggle,
  });

  final TvVpnStatus status;
  final bool isTransitioning;
  final String statusLabel;
  final Color statusAccent;
  final String buttonLabel;
  final Color buttonColor;
  final Color buttonForeground;
  final Color ringColor;
  final bool isStart;
  final bool hasProfile;
  final bool tunEnabled;
  final FocusNode focusNode;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final metrics = TvMetrics.of(context);
    final buttonSize = metrics.vpnButtonSize;
    final icon = switch (status) {
      TvVpnStatus.connected => AppGlyphs.vpn,
      TvVpnStatus.error => AppGlyphs.error,
      _ => AppGlyphs.bolt,
    };

    return TvCard(
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  shape: AppShape.circle.copyWith(
                    side: BorderSide(
                      color: statusAccent.withValues(alpha: 0.26),
                      width: 1.5,
                    ),
                  ),
                  color: statusAccent.withValues(alpha: 0.12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: TvButton(
                    glyph: icon,
                    label: buttonLabel,
                    circular: true,
                    filled: true,
                    autofocus: true,
                    size: buttonSize,
                    color: buttonColor,
                    foregroundColor: buttonForeground,
                    ringColor: ringColor,
                    loading: isTransitioning,
                    enabled: true,
                    focusNode: focusNode,
                    scrollIntoView: false,
                    semanticLabel: '$statusLabel — $buttonLabel',
                    onPressed: isTransitioning ? () {} : onToggle,
                  ),
                ),
              ),
              SizedBox(height: metrics.gap),
              Text(
                statusLabel,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TvTypography.heroStatus(
                  context,
                  compact: metrics.isCompact,
                ).copyWith(color: statusAccent),
              ),
              const SizedBox(height: 6),
              RepaintBoundary(
                child: _RunTimeSubtitle(
                  isStart: isStart,
                  hasProfile: hasProfile,
                  tunEnabled: tunEnabled,
                ),
              ),
              SizedBox(height: metrics.gap * 0.75),
              const RepaintBoundary(child: _TrafficSummaryStrip()),
            ],
          ),
        ),
      ),
    );
  }
}

class _RunTimeSubtitle extends ConsumerWidget {
  const _RunTimeSubtitle({
    required this.isStart,
    required this.hasProfile,
    required this.tunEnabled,
  });

  final bool isStart;
  final bool hasProfile;
  final bool tunEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final runTimeSeconds = isStart
        ? ref.watch(
            runTimeProvider.select((ms) => ms == null ? null : ms ~/ 1000),
          )
        : null;
    final text = runTimeSeconds != null
        ? '${appLocalizations.runTime}: ${getTimeText(runTimeSeconds * 1000)}'
        : (hasProfile
              ? (tunEnabled ? 'TUN' : appLocalizations.disconnected)
              : appLocalizations.nullProfileDesc);
    return Text(
      text,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TvTypography.rowSubtitle(context),
    );
  }
}

class _TrafficSummaryStrip extends ConsumerWidget {
  const _TrafficSummaryStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = TvThemeTokens.of(context);
    final appLocalizations = context.appLocalizations;
    final latest = ref.watch(
      trafficsProvider.select(
        (state) => state.list.safeLast(const Traffic()),
      ),
    );
    final total = ref.watch(totalTrafficProvider);
    final down = latest.down.traffic;
    final up = latest.up.traffic;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: tokens.blockBackground,
        shape: AppShape.xl.copyWith(
          side: BorderSide(color: tokens.cardBorder, width: 1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: _TrafficCell(
                glyph: AppGlyphs.arrowDown,
                glyphColor: tokens.colorScheme.primary,
                label: appLocalizations.download,
                speed: '${down.value} ${down.unit}/s',
                total: total.down.traffic.show,
              ),
            ),
            Container(
              width: 1,
              height: 40,
              color: tokens.dividerColor,
            ),
            Expanded(
              child: _TrafficCell(
                glyph: AppGlyphs.arrowUp,
                glyphColor: tokens.colorScheme.onSurfaceVariant,
                label: appLocalizations.upload,
                speed: '${up.value} ${up.unit}/s',
                total: total.up.traffic.show,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrafficCell extends StatelessWidget {
  const _TrafficCell({
    required this.glyph,
    required this.glyphColor,
    required this.label,
    required this.speed,
    required this.total,
  });

  final Glyph glyph;
  final Color glyphColor;
  final String label;
  final String speed;
  final String total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              GlyphIcon(glyph, size: 16, color: glyphColor),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TvTypography.caption(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            speed,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TvTypography.rowTitle(context, compact: true).toTabular,
          ),
          Text(
            total,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TvTypography.caption(context).toTabular,
          ),
        ],
      ),
    );
  }
}

class _QuickControlsColumn extends StatelessWidget {
  const _QuickControlsColumn({
    required this.profileName,
    required this.hasProfile,
    required this.serverName,
    required this.groupName,
    required this.preferred,
    required this.mode,
    required this.settingsFocusNode,
    required this.onOpenProfiles,
    required this.onOpenServers,
    required this.onChangeMode,
    required this.onOpenConnections,
    required this.onOpenLogs,
    required this.onOpenSettings,
  });

  final String profileName;
  final bool hasProfile;
  final String serverName;
  final String? groupName;
  final bool preferred;
  final Mode mode;
  final FocusNode settingsFocusNode;
  final VoidCallback onOpenProfiles;
  final VoidCallback onOpenServers;
  final ValueChanged<Mode> onChangeMode;
  final VoidCallback onOpenConnections;
  final VoidCallback onOpenLogs;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final metrics = TvMetrics.of(context);
    final tokens = TvThemeTokens.of(context);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TvRowGroup(
            children: [
              TvListRow(
                glyph: AppGlyphs.profiles,
                title: appLocalizations.profile,
                subtitle: hasProfile ? null : appLocalizations.nullProfileDesc,
                value: profileName,
                color: Colors.transparent,
                onPressed: onOpenProfiles,
              ),
              TvListRow(
                glyph: AppGlyphs.proxies,
                title: appLocalizations.server,
                subtitle: groupName,
                value: serverName,
                preferred: preferred,
                color: Colors.transparent,
                onPressed: onOpenServers,
              ),
            ],
          ),
          SizedBox(height: metrics.gap * 0.75),
          TvCard(
            padding: EdgeInsets.all(metrics.isCompact ? 14 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    GlyphIcon(
                      AppGlyphs.split,
                      size: 22,
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      appLocalizations.outboundMode,
                      style: TvTypography.cardTitle(context, compact: true),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final (index, item) in Mode.values.indexed) ...[
                      if (index > 0) const SizedBox(width: 10),
                      Expanded(
                        child: _ModeChoiceTile(
                          mode: item,
                          selected: item == mode,
                          onPressed: () => onChangeMode(item),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: metrics.gap * 0.75),
          Row(
            children: [
              Expanded(
                child: TvButton(
                  glyph: AppGlyphs.connections,
                  label: appLocalizations.connections,
                  onPressed: onOpenConnections,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TvButton(
                  glyph: AppGlyphs.logs,
                  label: appLocalizations.logs,
                  onPressed: onOpenLogs,
                ),
              ),
            ],
          ),
          SizedBox(height: metrics.gap * 0.5),
          TvButton(
            focusNode: settingsFocusNode,
            glyph: AppGlyphs.settings,
            label: appLocalizations.settings,
            onPressed: onOpenSettings,
          ),
        ],
      ),
    );
  }
}

class _ConnectTraversalPolicy extends ReadingOrderTraversalPolicy {
  _ConnectTraversalPolicy({
    required this.connectNode,
    required this.topSettingsNode,
    required this.bottomSettingsNode,
  });

  final FocusNode connectNode;
  final FocusNode topSettingsNode;
  final FocusNode bottomSettingsNode;

  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    final isTopSettings =
        currentNode == topSettingsNode ||
        currentNode.ancestors.contains(topSettingsNode);
    final isBottomSettings =
        currentNode == bottomSettingsNode ||
        currentNode.ancestors.contains(bottomSettingsNode);
    final isConnect =
        currentNode == connectNode ||
        currentNode.ancestors.contains(connectNode);

    if (direction == TraversalDirection.down &&
        (isTopSettings || isBottomSettings) &&
        connectNode.canRequestFocus) {
      requestFocusCallback(connectNode);
      return true;
    }
    if (direction == TraversalDirection.up &&
        isConnect &&
        topSettingsNode.canRequestFocus) {
      requestFocusCallback(topSettingsNode);
      return true;
    }
    if (direction == TraversalDirection.right &&
        isTopSettings &&
        connectNode.canRequestFocus) {
      return false;
    }
    return super.inDirection(currentNode, direction);
  }
}

class _ModeChoiceTile extends StatelessWidget {
  const _ModeChoiceTile({
    required this.mode,
    required this.selected,
    required this.onPressed,
  });

  final Mode mode;
  final bool selected;
  final VoidCallback onPressed;

  Glyph get _glyph => switch (mode) {
    Mode.rule => AppGlyphs.rules,
    Mode.global => AppGlyphs.proxies,
    Mode.direct => AppGlyphs.target,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final colorScheme = tokens.colorScheme;
    final foreground = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return TvFocusable(
      selected: selected,
      color: selected ? colorScheme.primary : tokens.blockBackground,
      focusedColor: selected
          ? colorScheme.primary
          : tokens.focusedSurfaceColor,
      shape: AppShape.lg,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      semanticLabel: mode.label,
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          GlyphIcon(
            _glyph,
            size: 20,
            fill: selected ? 1 : 0,
            color: foreground,
          ),
          Flexible(
            child: Text(
              mode.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TvTypography.badge(context).copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}
