import 'game_table.interface.dart';

/// Notices a player gone from a table where nobody may play for them.
abstract interface class IAwayWatch {
  /// Watches [seat] at [table] until its game is over; [onAway] is called
  /// once, when its player has been disconnected for too long.
  void watch(IGameTable table, int seat, void Function() onAway);
}
