import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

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

sealed class ObserveResult {
  const ObserveResult();
}

final class Observing extends ObserveResult {
  const Observing(this.token);
  final String token;
}

final class ObservingNotAllowed extends ObserveResult {
  const ObservingNotAllowed();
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

  /// The names of everyone observing right now (connected).
  List<String> get observers;

  /// Lets [name] watch without a seat, if the table allows observers.
  ObserveResult observe(String name);

  /// The observer [token] was issued to, or null.
  String? observerFor(String token);

  /// An observer's connection opened or ended. Both fire [seatChanges].
  void connectObserver(String token, void Function() close);
  void disconnectObserver(String token, void Function() close);

  /// Records a live connection to [seat]. Any earlier connection to that
  /// seat is closed with its [close]: one seat, one connection.
  void connect(int seat, void Function() close);

  /// The connection [close] belonged to has ended. Ignored if a newer
  /// connection has taken the seat since.
  void disconnect(int seat, void Function() close);

  /// The player in [bySeat] asks for a computer player in [seat]: allowed for
  /// an empty seat, or one whose player is not connected.
  CommandResultDto seatAi(int bySeat, int seat);

  /// The player in [seat] steps away ([on]) and the computer plays for
  /// them, or comes back. Only for a seat a person has taken.
  CommandResultDto setAutopilot(int seat, {required bool on});

  /// The decision being timed, or null (no timer, or nobody timed to act).
  TurnClockDto? get turnClock;

  /// Fires whenever the timed decision changes or is extended.
  Stream<void> get turnClockChanges;

  /// [seat] asks for more time on their decision; allowed once per decision.
  CommandResultDto extendTurn(int seat);

  /// Submits [command] for [seat]; an accepted command is kept so the table
  /// can be rebuilt after a restart.
  CommandResultDto submit(int seat, CommandDto command);

  /// The table is gone for good: forget anything kept about it.
  void forget();
}
