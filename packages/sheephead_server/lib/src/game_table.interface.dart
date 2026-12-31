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

  /// What [seat] scored over the whole game, once it is over; null before.
  int? finalScore(int seat);

  /// [seat]'s accepted moves in order, each as the wire writes a command.
  List<Object?> movesOf(int seat);

  /// The finished hand from deal [number], to look back through with every
  /// card open; null while it is being played, or once it is too old.
  HandReviewDto? reviewHand(int number);

  /// Completes when the game is over: at once if it already is.
  Future<void> get finished;

  /// Kept even while nobody uses it: a table asked to wait for its player
  /// until its game is over, and not over yet.
  bool get isKeptWhileIdle;

  /// Only people play here (a human ranked match): seats are taken only
  /// through the match, never the ordinary table link.
  bool get isHumanOnly;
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

  /// Ends the game where it stands: no more moves are taken (a human
  /// ranked match a player has left).
  void endEarly();

  /// A move has been made in the hand now being played. Between hands a
  /// human ranked match waits for everyone; mid-hand, a player gone too
  /// long ends it.
  bool get isHandUnderway;

  /// Each seat's points so far, in seat order: 0 before any hand is scored.
  List<int> get runningTotals;

  /// Seats that let their decision's time run out where nobody may move
  /// for them (a human ranked match); empty at any other table.
  Stream<int> get stalled;

  /// Whether [endEarly] has ended the game.
  bool get isEndedEarly;

  /// The table is gone for good: forget anything kept about it.
  void forget();
}
