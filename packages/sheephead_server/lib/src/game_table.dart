import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'ai_seater.interface.dart';
import 'autopilots.interface.dart';
import 'game_table.interface.dart';
import 'move_log.interface.dart';
import 'seat.dto.dart';
import 'stall_report.interface.dart';
import 'table_journal.interface.dart';
import 'token_source.interface.dart';
import 'turn_clock.interface.dart';

/// One table. It also watches its game, so each decision by a seated
/// player is timed when the table has a turn timer.
class GameTable implements IGameTable, IGameObserver {
  GameTable(
    this.code,
    this.session,
    this._tokens,
    this._journal,
    this._aiSeater,
    this._autopilots,
    this._turnClock,
    List<SeatDto> seats, {
    Map<String, int> seatByToken = const {},
    bool isObservingAllowed = false,
    bool isKeptUntilOver = false,
    bool isHumanOnly = false,
    IStallReport? stalls,
    IMoveLog? moves,
    IHandLog? hands,
    IHandReviewer? reviewer,
  }) : _isKeptUntilOver = isKeptUntilOver,
       _isHumanOnly = isHumanOnly,
       _stalls = stalls,
       _moves = moves,
       _hands = hands,
       _reviewer = reviewer,
       _seats = List.of(seats),
       _seatByToken = Map.of(seatByToken),
       _isObservingAllowed = isObservingAllowed;

  @override
  final String code;
  @override
  final IGameSession session;
  final ITokenSource _tokens;
  final ITableJournal _journal;
  final IAiSeater _aiSeater;
  final IAutopilots _autopilots;
  final ITurnClock _turnClock;
  final _clockChanges = StreamController<void>.broadcast(sync: true);
  final List<SeatDto> _seats;
  final Map<String, int> _seatByToken;
  final Map<int, void Function()> _closeBySeat = {};
  final _changes = StreamController<void>.broadcast(sync: true);
  final bool _isObservingAllowed;
  final bool _isKeptUntilOver;
  final bool _isHumanOnly;
  final IStallReport? _stalls;

  @override
  Stream<int> get stalled => _stalls?.stalled ?? const Stream.empty();

  @override
  bool get isHumanOnly => _isHumanOnly;

  @override
  int? finalScore(int seat) => switch (session.viewFor(PlayerId(seat)).phase) {
    GameResultPhaseViewDto(:final standings) =>
      standings.firstWhere((s) => s.id == PlayerId(seat)).runningTotal,
    _ => null,
  };

  final _finished = Completer<void>();

  /// Every move at the table, if it is being noted.
  final IMoveLog? _moves;

  @override
  List<Object?> movesOf(int seat) => [
    for (final move in _moves?.moves ?? const <Map<String, Object?>>[])
      if (move['seat'] == seat) move['command'],
  ];

  /// The finished hands, if they are being kept, and who reviews them.
  final IHandLog? _hands;
  final IHandReviewer? _reviewer;

  @override
  HandReviewDto? reviewHand(int number) {
    final hand = _hands?.finishedHand(number);
    return hand == null ? null : _reviewer?.review(hand);
  }

  @override
  Future<void> get finished {
    _noteIfFinished();
    return _finished.future;
  }

  void _noteIfFinished() {
    if (!_finished.isCompleted && finalScore(0) != null) _finished.complete();
  }

  @override
  bool get isKeptWhileIdle => _isKeptUntilOver && finalScore(0) == null;
  final Map<String, String> _observerByToken = {};
  final Map<String, void Function()> _closeByObserver = {};

  @override
  List<SeatDto> get seats => List.unmodifiable([
    for (final (index, seat) in _seats.indexed)
      SeatDto(
        kind: seat.kind,
        name: seat.name,
        isConnected:
            seat.kind == SeatKind.ai || _closeBySeat.containsKey(index),
        isAutopilot: _autopilots.isEngaged(index),
      ),
  ]);

  @override
  Stream<void> get seatChanges => _changes.stream;

  @override
  JoinResult join(String name) {
    final seat = _seats.indexWhere((s) => s.kind == SeatKind.open);
    if (seat < 0) return const TableFull();
    _seats[seat] = SeatDto(kind: SeatKind.human, name: name);
    final token = _tokens.token();
    _seatByToken[token] = seat;
    _journal.recordJoin(seat, name, token);
    _seatsChanged();
    _changes.add(null);
    return Joined(seat: seat, token: token);
  }

  @override
  int? seatFor(String token) => _seatByToken[token];

  @override
  List<String> get observers => [
    for (final token in _closeByObserver.keys) _observerByToken[token]!,
  ];

  @override
  ObserveResult observe(String name) {
    if (!_isObservingAllowed) return const ObservingNotAllowed();
    final token = _tokens.token();
    _observerByToken[token] = name;
    return Observing(token);
  }

  @override
  String? observerFor(String token) => _observerByToken[token];

  @override
  void connectObserver(String token, void Function() close) {
    _closeByObserver[token]?.call();
    _closeByObserver[token] = close;
    _changes.add(null);
  }

  @override
  void disconnectObserver(String token, void Function() close) {
    if (_closeByObserver[token] != close) return;
    _closeByObserver.remove(token);
    _changes.add(null);
  }

  @override
  void connect(int seat, void Function() close) {
    _closeBySeat[seat]?.call();
    _closeBySeat[seat] = close;
    _seatsChanged();
    _changes.add(null);
  }

  @override
  void disconnect(int seat, void Function() close) {
    if (_closeBySeat[seat] != close) return;
    _closeBySeat.remove(seat);
    _seatsChanged();
    _changes.add(null);
  }

  @override
  CommandResultDto seatAi(int bySeat, int seat) {
    if (_isHumanOnly) return const Rejected(_peopleOnly);
    if (seat < 0 || seat >= _seats.length) {
      return Rejected('There is no seat $seat.');
    }
    final current = _seats[seat];
    final isFree =
        current.kind == SeatKind.open ||
        (current.kind == SeatKind.human && !_closeBySeat.containsKey(seat));
    if (!isFree) {
      return const Rejected('That seat is taken by someone who is connected.');
    }
    _autopilots.release(seat);
    // Whoever had the seat can no longer reconnect to it.
    _seatByToken.removeWhere((_, s) => s == seat);
    _seats[seat] = SeatDto(kind: SeatKind.ai, name: AiKind.rules.name);
    _journal.recordAi(seat, AiKind.rules);
    _aiSeater.seat(seat, AiKind.rules);
    _seatsChanged();
    _changes.add(null);
    return const Accepted();
  }

  @override
  TurnClockDto? get turnClock => _turnClock.state;

  @override
  Stream<void> get turnClockChanges => _clockChanges.stream;

  @override
  CommandResultDto extendTurn(int seat) {
    if (!_turnClock.extend(seat)) {
      return const Rejected('No more time to give on this decision.');
    }
    _clockChanges.add(null);
    return const Accepted();
  }

  /// A new state: a new decision, timed afresh.
  @override
  void onChanged() {
    _noteIfFinished();
    _turnClock.rest(_timedSeat());
    _clockChanges.add(null);
  }

  /// Who sits where changed: re-time only if someone else is now timed.
  void _seatsChanged() {
    final seat = _timedSeat();
    if (seat == _turnClock.state?.seat) return;
    _turnClock.rest(seat);
    _clockChanges.add(null);
  }

  /// The seated person the game is waiting on, unless the computer is
  /// already playing for them.
  int? _timedSeat() {
    if (_isHumanOnly && !_isPlayOn) return null;
    final seat = session.spectatorView().revealed?.actingId?.value;
    if (seat == null || _seats[seat].kind != SeatKind.human) return null;
    return _autopilots.isEngaged(seat) ? null : seat;
  }

  @override
  CommandResultDto setAutopilot(int seat, {required bool on}) {
    if (seat < 0 || seat >= _seats.length) {
      return Rejected('There is no seat $seat.');
    }
    if (_seats[seat].kind != SeatKind.human) {
      return const Rejected('Only a seated player can step away.');
    }
    if (_isHumanOnly && on) return const Rejected(_peopleOnly);
    if (on) {
      _autopilots.engage(seat);
    } else {
      _autopilots.release(seat);
    }
    _seatsChanged();
    _changes.add(null);
    return const Accepted();
  }

  @override
  CommandResultDto submit(int seat, CommandDto command) {
    if (_isEndedEarly) return const Rejected('This match has ended.');
    if (_isHumanOnly && _seats.any((s) => s.kind == SeatKind.open)) {
      return const Rejected('Play begins once every seat is taken.');
    }
    if (_isHumanOnly && !isHandUnderway && _isAnyoneAway) {
      return const Rejected('Waiting for everyone to be back at the table.');
    }
    final result = session.submit(command);
    if (result is Accepted) {
      _journal.recordCommand(seat, command);
      _handOfLastMove = _handsRemaining;
    }
    return result;
  }

  @override
  List<int> get runningTotals {
    final standings = session.spectatorView().standings;
    return [
      for (var seat = 0; seat < _seats.length; seat++)
        standings
                .where((s) => s.id == PlayerId(seat))
                .firstOrNull
                ?.runningTotal ??
            0,
    ];
  }

  /// The hands remaining when the last move was made: while it still
  /// matches, that move's hand is the one being played.
  int? _handOfLastMove;

  int get _handsRemaining => session.spectatorView().handsRemaining;

  @override
  bool get isHandUnderway => _handOfLastMove == _handsRemaining;

  bool get _isAnyoneAway => [
    for (var seat = 0; seat < _seats.length; seat++)
      if (!_closeBySeat.containsKey(seat)) seat,
  ].isNotEmpty;

  /// At a table for people only, play is on: every seat taken, the match
  /// not ended, and not paused between hands for someone away.
  bool get _isPlayOn =>
      !_seats.any((s) => s.kind == SeatKind.open) &&
      !_isEndedEarly &&
      (isHandUnderway || !_isAnyoneAway);

  var _isEndedEarly = false;

  @override
  bool get isEndedEarly => _isEndedEarly;

  @override
  void endEarly() {
    _isEndedEarly = true;
    _seatsChanged();
    _changes.add(null);
  }

  static const _peopleOnly = 'Only people play at this table.';

  @override
  void forget() => _journal.discard();
}
