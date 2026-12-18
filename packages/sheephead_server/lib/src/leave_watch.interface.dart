import 'game_table.interface.dart';

/// Notices a player leaving a hand that has to be finished: away too long,
/// or handing their seat to the computer.
abstract interface class ILeaveWatch {
  /// Watches [seat] at [table] until its game is over. A player away for
  /// the grace is handed to the computer; [onLeft] is called once, the
  /// first time the computer plays for them.
  void watch(IGameTable table, int seat, void Function() onLeft);
}
