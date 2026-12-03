import 'dart:async';

import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/plugins/tile.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TileManager extends ConsumerStatefulWidget {
  final Widget child;

  const TileManager({super.key, required this.child});

  @override
  ConsumerState<TileManager> createState() => _TileContainerState();
}

class _TileContainerState extends ConsumerState<TileManager> with TileListener {
  @override
  Widget build(BuildContext context) {
    return widget.child;
  }

  bool get isStart => ref.read(isStartProvider);

  @override
  Future<void> onStart() async {
    // A tile start can arrive before bootstrap has built the providers, where
    // setRunning() is a no-op and the command would be dropped.
    if (!ref.read(initProvider)) {
      await _waitForInit();
    }
    if (!mounted) return;
    if (isStart && ref.read(coreStatusProvider) == CoreStatus.connected) {
      return;
    }
    unawaited(ref.read(setupActionProvider.notifier).setRunning(true));
    unawaited(app?.tip(currentAppLocalizations.startVpn));
    super.onStart();
  }

  Future<void> _waitForInit() {
    if (ref.read(initProvider)) {
      return Future.value();
    }
    final initialized = Completer<void>();
    ref.listenManual(
      initProvider,
      (_, ready) {
        if (ready && !initialized.isCompleted) {
          initialized.complete();
        }
      },
      fireImmediately: true,
    );
    return initialized.future;
  }

  @override
  void initState() {
    super.initState();
    tile?.addListener(this);
  }

  @override
  void dispose() {
    tile?.removeListener(this);
    super.dispose();
  }
}
