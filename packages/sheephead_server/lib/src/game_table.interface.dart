import 'package:sheephead_engine/sheephead_engine.dart';

import 'seat.dto.dart';

sealed class JoinResult {
  const JoinResult();
}

final class Joined extends JoinResult {
  const Joined({required this.seat, required this.token});
  final int seat;
  final String token;
}

final class TableFull extends JoinResult {
  const TableFull();
}

/// One game in progress and who sits at it.
abstract interface class IGameTable {
  String get code;
  IGameSession get session;
  List<SeatDto> get seats;

  /// Fires whenever someone joins, connects, disconnects or is replaced.
  Stream<void> get seatChanges;

  /// Seats [name] in the first open seat.
  JoinResult join(String name);

  /// The seat [token] was issued for, or null.
  int? seatFor(String token);

  /// Records a live connection to [seat]. Any earlier connection to that
  /// seat is closed with its [close]: one seat, one connection.
  void connect(int seat, void Function() close);

  /// The connection [close] belonged to has ended. Ignored if a newer
  /// connection has taken the seat since.
  void disconnect(int seat, void Function() close);

  /// The player in [bySeat] asks for a computer player in [seat]: allowed for
  /// an empty seat, or one whose player is not connected.
  CommandResultDto seatAi(int bySeat, int seat);

  /// Submits [command] for [seat]; an accepted command is kept so the table
  /// can be rebuilt after a restart.
  CommandResultDto submit(int seat, CommandDto command);

  /// The table is gone for good: forget anything kept about it.
  void forget();
}
