import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/models/models.dart';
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

class ConnectionsScreen extends ConsumerStatefulWidget {
  const ConnectionsScreen({
    super.key,
    this.connectionsReader,
  });

  final Future<List<TrackerInfo>> Function()? connectionsReader;

  @override
  ConsumerState<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

const _requestTimeout = Duration(seconds: 5);

class _ConnectionsScreenState extends ConsumerState<ConnectionsScreen>
    with WidgetsBindingObserver, ActivePollingMixin<ConnectionsScreen> {
  CoreController get _core => ref.read(coreHandlerProvider);

  final TvFocusMemory _rowMemory = TvFocusMemory();
  final FocusNode _emptyFocus = FocusNode(debugLabel: 'tv_connections_empty');
  final _speedRanker = TrackerSpeedRanker();
  List<TrackerInfo> _connections = const [];
  var _loaded = false;
  var _coreStatus = CoreStatus.connected;

  bool get _coreConnected => _coreStatus == CoreStatus.connected;

  @override
  bool get canPoll => super.canPoll && _coreConnected;

  @override
  Duration get pollInterval => const Duration(seconds: 1);

  @override
  void initState() {
    super.initState();
    _coreStatus = ref.read(coreStatusProvider);
    ref.listenManual(coreStatusProvider, (_, next) {
      if (next == _coreStatus) {
        return;
      }
      setState(() => _coreStatus = next);
      if (next == CoreStatus.connected) {
        startPolling();
      } else {
        stopPolling();
      }
    });
  }

  @override
  void dispose() {
    _emptyFocus.dispose();
    _rowMemory.dispose();
    super.dispose();
  }

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (!_coreConnected) {
      return;
    }
    final items = await _readConnections();
    if (!isCurrent() || !_coreConnected || !mounted) {
      return;
    }
    if (items != null) {
      setState(() {
        _loaded = true;
        _connections = _speedRanker.rank(items, DateTime.now());
      });
    } else if (!_loaded) {
      setState(() => _loaded = true);
    }
  }

  Future<List<TrackerInfo>?> _readConnections() async {
    try {
      final reader = widget.connectionsReader;
      return await (reader != null ? reader() : _core.getConnections())
          .timeout(_requestTimeout);
    } catch (_) {
      return null;
    }
  }

  Future<void> _closeAll() async {
    if (!_coreConnected) {
      return;
    }
    try {
      await _core.closeConnections().timeout(_requestTimeout);
      if (!mounted) {
        return;
      }
      setState(() => _connections = const []);
    } catch (_) {}
  }

  Future<void> _closeOne(String id) async {
    if (!_coreConnected) {
      return;
    }
    try {
      await _core.closeConnection(id).timeout(_requestTimeout);
      final items = await _readConnections();
      if (!mounted || items == null) {
        return;
      }
      setState(() {
        _connections = _speedRanker.rank(items, DateTime.now());
      });
    } catch (_) {}
  }

  Future<void> _showDetails(TrackerInfo info) async {
    final appLocalizations = context.appLocalizations;
    _rowMemory.markFocused(info.id);
    final metadata = info.metadata;
    await showTvMenuDialog(
      context: context,
      title: info.title.isEmpty ? info.id : info.title,
      subtitle: '${metadata.network.toUpperCase()}  ·  ${info.rule}',
      options: [
        TvMenuOption(
          glyph: AppGlyphs.info,
          label: appLocalizations.host,
          subtitle: metadata.host.isEmpty ? metadata.destinationIP : metadata.host,
          onSelected: () {},
        ),
        if (info.chains.isNotEmpty)
          TvMenuOption(
            glyph: AppGlyphs.proxies,
            label: appLocalizations.proxyChains,
            subtitle: info.chains.reversed.join(' → '),
            onSelected: () {},
          ),
        if (metadata.process.isNotEmpty)
          TvMenuOption(
            glyph: AppGlyphs.appsList,
            label: appLocalizations.process,
            subtitle: metadata.process,
            onSelected: () {},
          ),
        TvMenuOption(
          glyph: AppGlyphs.block,
          label: appLocalizations.blockConnection,
          destructive: true,
          onSelected: () => unawaited(_closeOne(info.id)),
        ),
      ],
    );
    if (!mounted) {
      return;
    }
    final node = _rowMemory.resolveTarget([for (final item in _connections) item.id]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && node != null && node.canRequestFocus) {
        node.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final metrics = TvMetrics.of(context);
    final tokens = TvThemeTokens.of(context);

    _rowMemory.prune({for (final item in _connections) item.id});

    final Widget body;
    if (!_coreConnected) {
      body = TvStatePanel(
        glyph: AppGlyphs.warning,
        title: '${appLocalizations.coreStatus}: ${appLocalizations.disconnected}',
        isError: true,
      );
    } else if (!_loaded) {
      body = TvStatePanel(
        glyph: AppGlyphs.connections,
        title: appLocalizations.loading,
        loading: true,
      );
    } else if (_connections.isEmpty) {
      body = TvStatePanel(
        glyph: AppGlyphs.connections,
        title: appLocalizations.nullTip(appLocalizations.connections),
      );
    } else {
      body = TvFocusScope(
        focusNode: _rowMemory.nodeFor(_connections.first.id),
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: tvGap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _connections.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _ConnectionRow(
                  info: _connections[i],
                  focusNode: _rowMemory.nodeFor(_connections[i].id),
                  onPressed: () => _showDetails(_connections[i]),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return TvScaffold(
      title: appLocalizations.liveConnections,
      subtitle: _coreConnected
          ? '${_connections.length}'
          : appLocalizations.disconnected,
      actions: TvButton(
        glyph: AppGlyphs.clearAll,
        label: metrics.isCompact ? null : appLocalizations.closeConnections,
        circular: metrics.isCompact,
        size: metrics.headerHeight,
        enabled: _coreConnected && _connections.isNotEmpty,
        color: tokens.cardBackground,
        scrollIntoView: false,
        semanticLabel: appLocalizations.closeConnections,
        onPressed: _coreConnected && _connections.isNotEmpty ? _closeAll : null,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
          child: body,
        ),
      ),
    );
  }
}

class _ConnectionRow extends StatelessWidget {
  const _ConnectionRow({
    required this.info,
    required this.focusNode,
    required this.onPressed,
  });

  final TrackerInfo info;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = TvThemeTokens.of(context);
    final upSpeed = (info.uploadSpeed ?? 0).traffic;
    final downSpeed = (info.downloadSpeed ?? 0).traffic;
    final subtitleParts = [
      info.metadata.network.toUpperCase(),
      if (info.chains.isNotEmpty) info.chains.first,
      if (info.metadata.process.isNotEmpty) info.metadata.process,
    ];

    return TvListRow(
      compact: true,
      glyph: AppGlyphs.connections,
      focusNode: focusNode,
      title: info.title.isEmpty ? info.metadata.destinationIP : info.title,
      subtitle: subtitleParts.join('  ·  '),
      showChevron: false,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          TvStatusBadge(
            label: '↓ ${downSpeed.value} ${downSpeed.unit}/s',
            color: tokens.colorScheme.primary.withValues(alpha: 0.14),
            foregroundColor: tokens.colorScheme.primary,
          ),
          TvStatusBadge(
            label: '↑ ${upSpeed.value} ${upSpeed.unit}/s',
            color: tokens.insetBackground,
            foregroundColor: tokens.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
      onPressed: onPressed,
    );
  }
}
