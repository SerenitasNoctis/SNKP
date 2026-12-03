import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ConnectionsView extends ConsumerStatefulWidget {
  final ScrollController? scrollController;
  final Future<List<TrackerInfo>> Function()? connectionsReader;

  const ConnectionsView({
    super.key,
    this.scrollController,
    @visibleForTesting this.connectionsReader,
  });

  @override
  ConsumerState<ConnectionsView> createState() => _ConnectionsViewState();
}

const _requestTimeout = Duration(seconds: 5);
const _failureLogInterval = Duration(seconds: 30);

class _ConnectionsViewState extends ConsumerState<ConnectionsView>
    with
        WidgetsBindingObserver,
        ActivePollingMixin<ConnectionsView>,
        RouteMotionHoldMixin<ConnectionsView> {
  CoreController get _core => ref.read(coreHandlerProvider);

  final _listController = TrackerInfoListController();
  final _speedRanker = TrackerSpeedRanker();
  late final ScrollController _scrollController;
  var _loaded = false;
  var _coreStatus = CoreStatus.connected;
  DateTime? _lastFailureLogAt;

  bool get _coreConnected => _coreStatus == CoreStatus.connected;

  @override
  bool get canPoll => super.canPoll && _coreConnected;

  @override
  void initState() {
    super.initState();
    _coreStatus = ref.read(coreStatusProvider);
    ref.listenManual(coreStatusProvider, (_, next) {
      _onCoreStatusChanged(next);
    });
    _scrollController =
        widget.scrollController ?? sheetScrollController(context);
  }

  @override
  Duration get pollInterval => const Duration(seconds: 1);

  void _onCoreStatusChanged(CoreStatus status) {
    if (status == _coreStatus) {
      return;
    }
    setState(() => _coreStatus = status);
    if (status == CoreStatus.connected) {
      _lastFailureLogAt = null;
      startPolling();
    } else {
      stopPolling();
    }
  }

  List<IconButtonData> _buildActions() {
    return [
      IconButtonData(
        glyph: AppGlyphs.clearAll,
        tooltip: context.appLocalizations.closeConnections,
        onPressed: _coreConnected
            ? () => unawaited(_handleCloseConnections())
            : null,
      ),
    ];
  }

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (!_coreConnected) {
      return;
    }
    final trackerInfos = await _readConnections();
    if (!isCurrent() || !_coreConnected) {
      return;
    }
    _showConnections(trackerInfos);
  }

  Future<void> _refreshConnections() async {
    final trackerInfos = await _readConnections();
    if (!mounted || !_coreConnected) {
      return;
    }
    _showConnections(trackerInfos);
  }

  Future<List<TrackerInfo>?> _readConnections() async {
    try {
      final connectionsReader = widget.connectionsReader;
      final trackerInfos = await (connectionsReader != null
              ? connectionsReader()
              : _core.getConnections())
          .timeout(_requestTimeout);
      _lastFailureLogAt = null;
      return trackerInfos;
    } catch (error) {
      _logFailure('updateConnections error', error);
      return null;
    }
  }

  void _logFailure(String message, Object error) {
    final now = DateTime.now();
    final last = _lastFailureLogAt;
    if (last != null && now.difference(last) < _failureLogInterval) {
      return;
    }
    _lastFailureLogAt = now;
    commonPrint.log(
      '$message: $error',
      logLevel: coreFailureLogLevel(error),
    );
  }

  Future<void> _handleCloseConnections() async {
    if (!_coreConnected) {
      return;
    }
    try {
      await _core.closeConnections().timeout(_requestTimeout);
    } catch (error) {
      _logFailure('closeConnections error', error);
      return;
    }
    if (!mounted) {
      return;
    }
    _listController.setTrackerInfos(const []);
    await _refreshConnections();
  }

  void _showConnections(List<TrackerInfo>? trackerInfos) {
    final readAt = DateTime.now();
    if (!_loaded) {
      setState(() => _loaded = true);
      _applyConnections(trackerInfos, readAt);
      return;
    }
    updateWhenRouteSettled(() => _applyConnections(trackerInfos, readAt));
  }

  void _applyConnections(List<TrackerInfo>? trackerInfos, DateTime readAt) {
    if (trackerInfos == null) {
      return;
    }
    _listController.setTrackerInfos(_speedRanker.rank(trackerInfos, readAt));
  }

  Future<void> _handleBlockConnection(String id) async {
    if (!_coreConnected) {
      return;
    }
    try {
      await _core.closeConnection(id).timeout(_requestTimeout);
    } catch (error) {
      _logFailure('closeConnection error', error);
      return;
    }
    await _refreshConnections();
  }

  @override
  void dispose() {
    _listController.dispose();
    if (widget.scrollController == null) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return CommonScaffold(
      title: PageLabel.connections.label,
      onKeywordsUpdate: _listController.updateKeywords,
      searchState: AppBarSearchState(onSearch: _listController.search),
      iconActions: _buildActions(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_coreStatus == CoreStatus.disconnected)
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                context.contentTopPadding,
                16,
                8,
              ),
              child: const _CoreOfflineBanner(),
            ),
          Expanded(
            child: ValueListenableBuilder<TrackerInfosState>(
              valueListenable: _listController,
              builder: (context, state, _) {
                final connections = state.list;
                Widget buildAction(TrackerInfo trackerInfo) {
                  return _BlockConnectionButton(
                    onPressed: _coreConnected
                        ? () => unawaited(
                            _handleBlockConnection(trackerInfo.id),
                          )
                        : null,
                  );
                }

                return NullStatusSwitcher(
                  isLoading: !_loaded,
                  isEmpty: connections.isEmpty,
                  isSearching: state.isSearching,
                  nullStatus: NullStatus(
                    label: appLocalizations.nullTip(
                      appLocalizations.connections,
                    ),
                    illustration: NullStatusIllustration.connections,
                  ),
                  child: RecordTableFrame<TrackerInfo>(
                    tableId: 'connections',
                    items: connections,
                    columnsOf: (width) => trackerInfoColumns(
                      context,
                      width: width,
                      isLive: true,
                      actionBuilder: buildAction,
                    ),
                    builder: (context, table, connections) =>
                        TrackerInfoAnimatedList(
                          controller: _scrollController,
                          padding: EdgeInsets.only(
                            top: _coreStatus == CoreStatus.disconnected
                                ? 0
                                : context.contentTopPadding,
                            bottom: 16 + context.bottomInset,
                          ),
                          trackerInfos: connections,
                          table: table,
                          detailTitle: appLocalizations.details(
                            appLocalizations.connection,
                          ),
                          actionBuilder: buildAction,
                        ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CoreOfflineBanner extends StatelessWidget {
  const _CoreOfflineBanner();

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colorScheme.errorContainer,
        shape: AppShape.md,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            GlyphIcon(
              AppGlyphs.warning,
              size: 16,
              color: colorScheme.onErrorContainer,
            ),
            Expanded(
              child: Text(
                '${appLocalizations.coreStatus}: '
                '${appLocalizations.disconnected}',
                style: AppTextStyle.footnote.of(context).copyWith(
                  color: colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// One per live row: an IconButton would add a theme animation to each.
class _BlockConnectionButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const _BlockConnectionButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.appLocalizations.blockConnection,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onPressed,
          customBorder: AppShape.circle,
          child: SizedBox.square(
            dimension: 28,
            child: Center(
              child: GlyphIcon(
                AppGlyphs.block,
                size: 16,
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
