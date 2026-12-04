/// A short window after the OS reports resume. A Helper readiness timeout
/// inside it is treated as a machine still settling, not as proof that the
/// privileged Helper is unavailable.
final class DesktopWakeState {
  DesktopWakeState({this.window = const Duration(seconds: 30)});

  final Duration window;
  DateTime? _resumedAt;

  void markResumed([DateTime? now]) {
    _resumedAt = now ?? DateTime.now();
  }

  bool get isRecent {
    final resumedAt = _resumedAt;
    return resumedAt != null &&
        DateTime.now().difference(resumedAt) < window;
  }
}

final desktopWakeState = DesktopWakeState();
