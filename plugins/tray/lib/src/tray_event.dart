import 'tray_menu.dart';

sealed class TrayEvent {
  const TrayEvent();
}

final class TrayIconActivated extends TrayEvent {
  const TrayIconActivated();
}

final class TrayMenuRequested extends TrayEvent {
  const TrayMenuRequested();
}

/// The OS has resumed from sleep; the shell may need to re-check its network
/// state. Windows can report the same resume twice (automatic and suspend),
/// so listeners are expected to coalesce.
final class TraySystemResumed extends TrayEvent {
  const TraySystemResumed();
}

final class TrayMenuItemSelected extends TrayEvent {
  const TrayMenuItemSelected(this.item);

  final TrayMenuItem item;
}
