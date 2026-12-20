import 'away_watch.interface.dart';
import 'game_table.interface.dart';
import 'turn_timers.interface.dart';

/// Gives a player who drops off [grace] to come back before they count as
/// gone (Epic K.7c).
class GraceAwayWatch implements IAwayWatch {
  const GraceAwayWatch(this._timers, this._grace);

  final ITurnTimers _timers;
  final Duration _grace;

  @override
  void watch(IGameTable table, int seat, void Function() onAway) {
    void Function()? cancel;
    var isOver = false;
    void check() {
      if (isOver || table.seats[seat].isConnected) {
        cancel?.call();
        cancel = null;
        return;
      }
      cancel ??= _timers.after(_grace, () {
        isOver = true;
        onAway();
      });
    }

    check();
    final changes = table.seatChanges.listen((_) => check());
    table.finished.then((_) {
      isOver = true;
      changes.cancel();
      cancel?.call();
    });
  }
}
