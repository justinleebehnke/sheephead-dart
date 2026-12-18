import 'game_table.interface.dart';
import 'leave_watch.interface.dart';
import 'turn_timers.interface.dart';

/// Gives a player who drops off [grace] to come back before the computer
/// plays their seat.
class GraceLeaveWatch implements ILeaveWatch {
  const GraceLeaveWatch(this._timers, this._grace);

  final ITurnTimers _timers;
  final Duration _grace;

  @override
  void watch(IGameTable table, int seat, void Function() onLeft) {
    void Function()? cancel;
    var hasLeft = false;
    void check() {
      if (table.seats[seat].isAutopilot && !hasLeft) {
        hasLeft = true;
        onLeft();
      }
      if (table.seats[seat].isConnected) {
        cancel?.call();
        cancel = null;
      } else {
        cancel ??= _timers.after(_grace, () {
          table.setAutopilot(seat, on: true);
        });
      }
    }

    check();
    final changes = table.seatChanges.listen((_) => check());
    table.finished.then((_) {
      changes.cancel();
      cancel?.call();
    });
  }
}
