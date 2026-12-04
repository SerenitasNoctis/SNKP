import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/tv/tv_metrics.dart';
import 'package:fl_clash/tv/widgets/tv_button.dart';
import 'package:fl_clash/tv/widgets/tv_card.dart';
import 'package:fl_clash/tv/widgets/tv_focus_scope.dart';
import 'package:fl_clash/tv/widgets/tv_list.dart';
import 'package:fl_clash/tv/widgets/tv_screen.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'profiles_screen.dart';
import 'servers_screen.dart';
import 'settings_screen.dart';

enum _TvVpnStatus { disconnected, connecting, connected, error }

class ConnectScreen extends ConsumerStatefulWidget {
  const ConnectScreen({super.key});

  @override
  ConsumerState<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends ConsumerState<ConnectScreen> {
  static const _startErrorDelay = Duration(seconds: 2);

  final FocusNode _connectFocus = FocusNode(debugLabel: 'tv_connect');
  Timer? _startErrorTimer;
  var _showStartError = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(isStartProvider, (_, _) => _syncStartError());
    ref.listenManual(coreStatusProvider, (_, _) => _syncStartError());
    _syncStartError();
  }

  @override
  void dispose() {
    _startErrorTimer?.cancel();
    _connectFocus.dispose();
    super.dispose();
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

  void _toggle() {
    ref.read(commonActionProvider.notifier).toggleRunning();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final isStart = ref.watch(isStartProvider);
    final coreStatus = ref.watch(coreStatusProvider);
    final profile = ref.watch(currentProfileProvider);
    final groups = ref.watch(groupsProvider);
    final selectedMap = ref.watch(selectedMapProvider);
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final status = switch ((isStart, coreStatus)) {
      (true, CoreStatus.connected) => _TvVpnStatus.connected,
      (true, CoreStatus.disconnected) when _showStartError =>
        _TvVpnStatus.error,
      (true, CoreStatus.disconnected) => _TvVpnStatus.connecting,
      (_, CoreStatus.connecting) => _TvVpnStatus.connecting,
      _ => _TvVpnStatus.disconnected,
    };
    final group =
        groups.getGroup(profile?.currentGroupName ?? '') ??
        (groups.isEmpty ? null : groups.first);
    final selectedName = group == null
        ? ''
        : group.getCurrentSelectedName(selectedMap[group.name] ?? '');
    final statusLabel = switch (status) {
      _TvVpnStatus.connected => appLocalizations.connected,
      _TvVpnStatus.connecting => appLocalizations.connecting,
      _TvVpnStatus.disconnected => appLocalizations.disconnected,
      _TvVpnStatus.error => appLocalizations.error,
    };
    final statusColor = switch (status) {
      _TvVpnStatus.connected => colorScheme.success,
      _TvVpnStatus.connecting => colorScheme.primary,
      _TvVpnStatus.disconnected => colorScheme.onSurface,
      _TvVpnStatus.error => colorScheme.error,
    };
    final Widget statusIcon = switch (status) {
      _TvVpnStatus.connecting => CommonCircleLoading(
        size: 88,
        color: colorScheme.primary,
      ),
      _TvVpnStatus.connected => GlyphIcon(
        AppGlyphs.verified,
        size: 88,
        fill: 1,
        color: colorScheme.success,
      ),
      _TvVpnStatus.disconnected => GlyphIcon(
        AppGlyphs.vpn,
        size: 88,
        fill: 1,
        color: colorScheme.onSurfaceVariant,
      ),
      _TvVpnStatus.error => GlyphIcon(
        AppGlyphs.error,
        size: 88,
        fill: 1,
        color: colorScheme.error,
      ),
    };
    final buttonLabel = switch (status) {
      _TvVpnStatus.disconnected => appLocalizations.turnOn,
      _TvVpnStatus.connecting => appLocalizations.connecting,
      _TvVpnStatus.connected || _TvVpnStatus.error => appLocalizations.turnOff,
    };
    final (buttonColor, buttonForeground) = switch (status) {
      _TvVpnStatus.connected => (
        colorScheme.successContainer,
        colorScheme.onSuccessContainer,
      ),
      _TvVpnStatus.error => (
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
      ),
      _ => (colorScheme.success, colorScheme.onPrimary),
    };
    return CommonPopScope(
      onPop: (_) async {
        await system.back();
        return false;
      },
      child: TvScaffold(
        child: TvFocusScope(
          focusNode: _connectFocus,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const Spacer(),
                      statusIcon,
                      const SizedBox(height: 12),
                      Text(
                        statusLabel,
                        textAlign: TextAlign.center,
                        style: AppTextStyle.display
                            .of(context, emphasized: true)
                            .copyWith(color: statusColor),
                      ),
                      const SizedBox(height: 28),
                      Center(
                        child: TvButton(
                          glyph: status == _TvVpnStatus.connected
                              ? AppGlyphs.vpn
                              : AppGlyphs.bolt,
                          label: buttonLabel,
                          circular: true,
                          filled: true,
                          size: 240,
                          color: buttonColor,
                          foregroundColor: buttonForeground,
                          loading: status == _TvVpnStatus.connecting,
                          focusNode: _connectFocus,
                          onPressed: () {
                            if (status == _TvVpnStatus.connecting) {
                              return;
                            }
                            _toggle();
                          },
                        ),
                      ),
                      const SizedBox(height: tvSectionGap),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: tvReadingWidth,
                          ),
                          child: TvRowGroup(
                            children: [
                              TvListRow(
                                glyph: AppGlyphs.profiles,
                                title: appLocalizations.profile,
                                value: profile?.realLabel ?? '—',
                                color: Colors.transparent,
                                onPressed: () => _push(const ProfilesScreen()),
                              ),
                              TvListRow(
                                glyph: AppGlyphs.proxies,
                                title: appLocalizations.server,
                                value: selectedName.isEmpty
                                    ? '—'
                                    : selectedName,
                                preferred: group?.isPinned ?? false,
                                color: Colors.transparent,
                                onPressed: () => _push(const ServersScreen()),
                              ),
                              TvListRow(
                                glyph: AppGlyphs.rules,
                                title: appLocalizations.mode,
                                value: mode.label,
                                color: Colors.transparent,
                                onPressed: () => _push(const SettingsScreen()),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: tvGap,
                          children: [
                            TvButton(
                              glyph: AppGlyphs.profiles,
                              label: appLocalizations.profiles,
                              onPressed: () => _push(const ProfilesScreen()),
                            ),
                            TvButton(
                              glyph: AppGlyphs.settings,
                              label: appLocalizations.settings,
                              onPressed: () => _push(const SettingsScreen()),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
