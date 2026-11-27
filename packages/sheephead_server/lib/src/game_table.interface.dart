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

  /// Seats [name] in the first open seat.
  JoinResult join(String name);

  /// The seat [token] was issued for, or null.
  int? seatFor(String token);
}
