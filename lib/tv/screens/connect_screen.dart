import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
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
    final Widget statusIcon = switch (status) {
      _TvVpnStatus.connecting => CommonCircleLoading(
        size: 96,
        color: colorScheme.primary,
      ),
      _TvVpnStatus.connected => GlyphIcon(
        AppGlyphs.verified,
        size: 96,
        fill: 1,
        color: colorScheme.success,
      ),
      _TvVpnStatus.disconnected => GlyphIcon(
        AppGlyphs.vpn,
        size: 96,
        fill: 1,
        color: colorScheme.onSurfaceVariant,
      ),
      _TvVpnStatus.error => GlyphIcon(
        AppGlyphs.error,
        size: 96,
        fill: 1,
        color: colorScheme.error,
      ),
    };
    final buttonLabel = switch (status) {
      _TvVpnStatus.disconnected => appLocalizations.turnOn,
      _TvVpnStatus.connecting => appLocalizations.connecting,
      _TvVpnStatus.connected || _TvVpnStatus.error => appLocalizations.turnOff,
    };
    final labelStyle = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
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
                      Column(
                        children: [
                          statusIcon,
                          const SizedBox(height: 16),
                          Text(
                            statusLabel,
                            style: AppTextStyle.display
                                .of(context, emphasized: true)
                                .copyWith(
                                  color: status == _TvVpnStatus.error
                                      ? colorScheme.error
                                      : colorScheme.onSurface,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      Center(
                        child: TvButton(
                          glyph: AppGlyphs.bolt,
                          label: buttonLabel,
                          circular: true,
                          filled: status == _TvVpnStatus.disconnected,
                          loading: status == _TvVpnStatus.connecting,
                          focusNode: _connectFocus,
                          onPressed: () {
                            if (status == _TvVpnStatus.connecting) {
                              return;
                            }
                            ref
                                .read(commonActionProvider.notifier)
                                .toggleRunning();
                          },
                        ),
                      ),
                      const SizedBox(height: tvSectionGap),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Column(
                            children: [
                              TvListRow(
                                glyph: AppGlyphs.profiles,
                                title: appLocalizations.profile,
                                titleStyle: labelStyle,
                                value: profile?.realLabel ?? '—',
                                onPressed: () => _push(const ProfilesScreen()),
                              ),
                              const SizedBox(height: 12),
                              TvListRow(
                                glyph: AppGlyphs.proxies,
                                title: appLocalizations.server,
                                titleStyle: labelStyle,
                                value: selectedName.isEmpty
                                    ? '—'
                                    : selectedName,
                                preferred: group?.isPinned ?? false,
                                onPressed: () => _push(const ServersScreen()),
                              ),
                              const SizedBox(height: 12),
                              TvListRow(
                                glyph: AppGlyphs.rules,
                                title: appLocalizations.mode,
                                titleStyle: labelStyle,
                                value: mode.label,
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
                      if (status == _TvVpnStatus.error) ...[
                        const SizedBox(height: tvGap),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            decoration: ShapeDecoration(
                              color: colorScheme.errorContainer,
                              shape: AppShape.md,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GlyphIcon(
                                  AppGlyphs.error,
                                  size: 20,
                                  color: colorScheme.onErrorContainer,
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  appLocalizations.error,
                                  style: AppTextStyle.subheadline
                                      .of(context)
                                      .copyWith(
                                        color: colorScheme.onErrorContainer,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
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
