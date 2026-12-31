import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import '../drivers/player_connection.dart';
import 'waiting.dart';

/// A seat the spec controls, spoken to in game terms.
class Player {
  Player(
    this.name,
    this.seat,
    this.connection,
    this._codec,
    this._reconnect, [
    this._review,
  ]);

  final String name;
  final int seat;
  PlayerConnection connection;
  final Future<PlayerConnection> Function() _reconnect;

  final Future<HandReviewDto?> Function(int number)? _review;

  /// Looks back through the finished hand from deal [number]; null if the
  /// server won't show it.
  Future<HandReviewDto?> reviewsHand(int number) => _review!(number);

  /// The connection drops (closed from this side, like a closed laptop).
  Future<void> dropsConnection() => connection.close();

  /// Connects again with the same seat token, and waits to be shown the table.
  Future<void> reconnects() async {
    connection = await _reconnect();
    await sees((_) => true, what: 'any view after reconnecting');
  }

  final IProtocolCodec _codec;

  /// Every view this player has been shown, oldest first.
  List<PlayerViewDto> get views => [
    for (final message in connection.messages)
      if (message['type'] == 'view')
        _codec.decodeView(message['view'] as Map<String, Object?>)!,
  ];

  PlayerViewDto? get latestView => views.lastOrNull;

  bool get isToAct => latestView?.isMyTurnToAct ?? false;

  /// The names of the phases this player has been shown, in order.
  List<String> get phaseNames => [
    for (final view in views)
      view.phase.runtimeType.toString().replaceAll('PhaseViewDto', ''),
  ];

  Future<CommandResultDto> picks() => _send({'type': 'pick'});

  Future<CommandResultDto> passes() => _send({'type': 'pass'});

  Future<CommandResultDto> buries(String cards, {bool goingAlone = false}) =>
      _send({'type': 'bury', 'cards': cards.split(' '), 'chop': goingAlone});

  Future<CommandResultDto> stealsTheBlind() => _send({'type': 'steal'});

  Future<CommandResultDto> declinesTheSteal() =>
      _send({'type': 'declineSteal'});

  Future<CommandResultDto> plays(String card) =>
      _send({'type': 'playCard', 'card': card});

  /// Plays the first card this player may legally play.
  Future<CommandResultDto> playsAnyLegalCard() {
    final phase = latestView!.phase as TrickPlayPhaseViewDto;
    return plays(_codec.encodeCard(phase.legalCards.first));
  }

  /// Waits until this player has been shown a view satisfying [condition].
  Future<PlayerViewDto> sees(
    bool Function(PlayerViewDto view) condition, {
    String what = 'the expected view',
  }) {
    return waitFor(
      connection.changes,
      () => views.where(condition).firstOrNull,
      describe: () =>
          '$name never saw $what. Phases seen: ${phaseNames.join(', ')}',
    );
  }

  /// Waits until the latest view satisfies [condition].
  Future<PlayerViewDto> isShown(
    bool Function(PlayerViewDto view) condition, {
    String what = 'the expected view',
  }) {
    return waitFor(
      connection.changes,
      () {
        final view = latestView;
        return view != null && condition(view) ? view : null;
      },
      describe: () =>
          '$name is not shown $what. Last: ${phaseNames.lastOrNull}',
    );
  }

  /// The latest seat list the server pushed: who sits where, and who is
  /// connected.
  List<TableSeatDto> get seats {
    final latest = connection.messages
        .where((m) => m['type'] == 'seats')
        .lastOrNull;
    return latest == null ? const [] : _codec.decodeSeats(latest['seats'])!;
  }

  /// Waits until the pushed seat list satisfies [condition].
  Future<List<TableSeatDto>> seesSeats(
    bool Function(List<TableSeatDto> seats) condition, {
    String what = 'the expected seats',
  }) {
    return waitFor(
      connection.changes,
      () => condition(seats) ? seats : null,
      describe: () => '$name never saw $what.',
    );
  }

  /// Waits until the server says the match has ended early.
  Future<void> isToldTheMatchEnded() => waitFor(
    connection.changes,
    () => connection.messages.any((m) => m['type'] == 'ended') ? true : null,
    describe: () => '$name was never told the match ended.',
  );

  /// The names of everyone observing, as last pushed by the server.
  List<String> get observers {
    final latest = connection.messages
        .where((m) => m['type'] == 'observers')
        .lastOrNull;
    return latest == null
        ? const []
        : [for (final name in latest['names']! as List) name as String];
  }

  /// Waits until the pushed list of observers satisfies [condition].
  Future<List<String>> seesObservers(
    bool Function(List<String> names) condition, {
    String what = 'the expected observers',
  }) {
    return waitFor(
      connection.changes,
      () => condition(observers) ? observers : null,
      describe: () => '$name never saw $what; last saw $observers.',
    );
  }

  /// Asks for more time on the current decision.
  Future<CommandResultDto> asksForMoreTime() =>
      _answer(connection.sendMoreTime(), 'more time');

  /// The turn being timed, as last pushed by the server; null when none is.
  TurnClockDto? get turnClock {
    final latest = connection.messages
        .where((m) => m['type'] == 'turnClock')
        .lastOrNull;
    return latest == null ? null : _codec.decodeTurnClock(latest['clock']);
  }

  /// Waits until the pushed turn clock satisfies [condition].
  Future<TurnClockDto?> seesTurnClock(
    bool Function(TurnClockDto? clock) condition, {
    String what = 'the expected turn clock',
  }) async {
    await waitFor(
      connection.changes,
      () => condition(turnClock) ? true : null,
      describe: () => '$name never saw $what.',
    );
    return turnClock;
  }

  /// Steps away: the computer plays this seat until they are back.
  Future<CommandResultDto> letsTheComputerPlay() =>
      _answer(connection.sendAutopilot(on: true), 'autopilot on');

  /// Takes the seat back from the computer.
  Future<CommandResultDto> isBack() =>
      _answer(connection.sendAutopilot(on: false), 'autopilot off');

  Future<CommandResultDto> _answer(int id, String what) async {
    final reply = await waitFor(
      connection.changes,
      () => connection.messages
          .where((m) => m['type'] == 'result' && m['id'] == id)
          .firstOrNull,
      describe: () => '$name got no answer to $what.',
    );
    return _codec.decodeResult(reply['result'] as Map<String, Object?>)!;
  }

  /// Puts a computer player into [seat].
  Future<CommandResultDto> seatsAComputerIn(int seat) async {
    final id = connection.sendSeatAi(seat);
    final reply = await waitFor(
      connection.changes,
      () => connection.messages
          .where((m) => m['type'] == 'result' && m['id'] == id)
          .firstOrNull,
      describe: () => '$name got no answer to seating a computer.',
    );
    return _codec.decodeResult(reply['result'] as Map<String, Object?>)!;
  }

  Future<CommandResultDto> _send(Map<String, Object?> command) async {
    final id = connection.sendCommand(command);
    final reply = await waitFor(
      connection.changes,
      () => connection.messages
          .where((m) => m['type'] == 'result' && m['id'] == id)
          .firstOrNull,
      describe: () => '$name got no answer to $command.',
    );
    return _codec.decodeResult(reply['result'] as Map<String, Object?>)!;
  }
}
