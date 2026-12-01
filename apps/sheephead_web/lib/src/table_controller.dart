import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_client.interface.dart';

/// Paces the game for a person, exactly as the terminal does: decision
/// snapshots show at once; a result frame (a finished trick, a settled
/// hand, a passed-out deal) stays up until [proceed], with what follows
/// buffered behind it.
class TableController extends ChangeNotifier {
  TableController(
    this._client,
    this._advisor, {
    this.tableCode,
    this.isObserving = false,
  }) : _shown = _client.view {
    _views = _client.views.listen(_arrived);
    _statuses = _client.status.listen((s) {
      connection = s;
      notifyListeners();
    });
    _seatWatch = _client.seats.listen((s) {
      seats = s;
      notifyListeners();
    });
    _observerWatch = _client.observers.listen((names) {
      observers = names;
      notifyListeners();
    });
    _clockWatch = _client.turnClock.listen(_clockArrived);
  }

  final IGameClient _client;
  final IAdvisor _advisor;

  /// Online tables have a code to share; offline games do not.
  final String? tableCode;

  final List<PlayerViewDto> _buffered = [];
  late final StreamSubscription<PlayerViewDto> _views;
  late final StreamSubscription<String?> _statuses;
  late final StreamSubscription<List<TableSeatDto>> _seatWatch;
  late final StreamSubscription<List<String>> _observerWatch;
  late final StreamSubscription<TurnClockDto?> _clockWatch;
  Timer? _ticker;
  DateTime _clockReceived = DateTime.now();

  /// The decision being timed, if the table has a turn timer.
  TurnClockDto? turnClock;

  /// Whole seconds left on [turnClock], counted down here between updates.
  int get secondsLeft {
    final clock = turnClock;
    if (clock == null) return 0;
    final gone = DateTime.now().difference(_clockReceived).inSeconds;
    return clock.secondsLeft - gone < 0 ? 0 : clock.secondsLeft - gone;
  }

  Future<void> askMoreTime() async {
    final result = await _client.askMoreTime();
    if (result case Rejected(:final reason)) message = reason;
    notifyListeners();
  }

  void _clockArrived(TurnClockDto? clock) {
    turnClock = clock;
    _clockReceived = DateTime.now();
    _ticker?.cancel();
    _ticker = clock == null
        ? null
        : Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
    notifyListeners();
  }

  /// Everyone watching this online table, who can see every card.
  List<String> observers = const [];

  /// This client joined to watch: it sees every card and never plays. (A
  /// player at a face-up table also sees every card, but is not observing.)
  final bool isObserving;

  /// Watching rather than playing: an observer, or a dealer sitting their
  /// hand out. Either sees every card and has nothing to decide.
  bool get isWatching => isObserving || _shown.isISittingOut;

  /// Who sits where, at an online table.
  List<TableSeatDto> seats = const [];
  PlayerViewDto _shown;

  /// The last refusal or hint, shown until the next action.
  String? message;

  /// A connection problem, or null.
  String? connection;

  /// Show the hint by itself on every decision, a setting for this player.
  bool isAutoHint = false;

  /// Show each card's strength and points, and the highest card still out:
  /// a guide for new players, for this player only.
  bool isCardGuide = false;

  /// The computer is playing for this player while they are away.
  bool isAutopilot = false;

  /// The table allows counting aids; each is the player's own choice.
  bool get isCountingAidAllowed => _shown.isCountingAidAllowed;
  bool _isCardTracker = false;
  bool _isTrumpCount = false;
  bool _isHandPoints = false;

  /// Every card, with the ones played crossed off.
  bool get showsCardTracker => isCountingAidAllowed && _isCardTracker;

  /// How many of the 14 trump have been played.
  bool get showsTrumpCount => isCountingAidAllowed && _isTrumpCount;

  /// Card points each player has taken this hand.
  bool get showsHandPoints => isCountingAidAllowed && _isHandPoints;

  void toggleCardTracker() {
    _isCardTracker = !_isCardTracker;
    notifyListeners();
  }

  void toggleTrumpCount() {
    _isTrumpCount = !_isTrumpCount;
    notifyListeners();
  }

  void toggleHandPoints() {
    _isHandPoints = !_isHandPoints;
    notifyListeners();
  }

  /// The cards picked so far for a bury.
  final Set<Card> burySelection = {};

  PlayerViewDto get view => _shown;

  bool get isHolding => _isResultFrame(_shown);

  void proceed() {
    var next = _shown;
    while (_buffered.isNotEmpty) {
      next = _buffered.removeAt(0);
      if (_isResultFrame(next)) break;
    }
    _show(next);
  }

  Future<void> act(CommandDto command) async {
    message = null;
    notifyListeners();
    final result = await _client.submit(command);
    if (result case Rejected(:final reason)) {
      message = reason;
      notifyListeners();
    }
  }

  /// What to call a player: their name at an online table, otherwise their
  /// seat.
  String nameOf(PlayerId id) {
    final seat = seats.where((s) => s.seat == id.value).firstOrNull;
    if (seat == null || seat.kind != TableSeatKind.human || seat.name.isEmpty) {
      return 'Player ${id.value}';
    }
    return seat.isAutopilot ? '${seat.name} (away)' : seat.name;
  }

  /// Who the game is waiting for, when it is not this player; and the seat
  /// a computer player may take over, when the game is stuck on it.
  ({String text, int? openSeat})? get waiting {
    final view = _client.view;
    if (view.isMyTurnToAct) return null;
    final acting = view.opponents.where((o) => o.isToAct).firstOrNull;
    if (acting == null) return null;
    final number = acting.id.value;
    final seat = seats.where((s) => s.seat == number).firstOrNull;
    if (seat == null) return null;
    return switch (seat.kind) {
      TableSeatKind.ai => null,
      // The computer is playing for them: no wait worth mentioning.
      TableSeatKind.human when seat.isAutopilot => null,
      TableSeatKind.open => (
        text: 'Waiting for Player $number — nobody has joined that seat.',
        openSeat: number,
      ),
      TableSeatKind.human when !seat.isConnected => (
        text: '${seat.name} (Player $number) is disconnected.',
        openSeat: number,
      ),
      TableSeatKind.human => (
        text: 'Waiting for ${seat.name} (Player $number)…',
        openSeat: null,
      ),
    };
  }

  /// Steps away from the table ([on]), or comes back to it.
  Future<void> setAutopilot({required bool on}) async {
    message = null;
    final result = await _client.setAutopilot(on: on);
    switch (result) {
      case Accepted():
        isAutopilot = on;
        if (on && _buffered.isNotEmpty) {
          final latest = _buffered.last;
          _buffered.clear();
          _show(latest);
        }
      case Rejected(:final reason):
        message = reason;
    }
    notifyListeners();
  }

  Future<void> seatComputer(int seat) async {
    message = null;
    final result = await _client.seatAi(seat);
    if (result case Rejected(:final reason)) message = reason;
    notifyListeners();
  }

  void toggleBury(Card card) {
    if (!burySelection.remove(card)) burySelection.add(card);
    message = null;
    notifyListeners();
  }

  void hint() {
    message =
        (isWatching ? null : _hintText()) ?? 'Nothing to decide right now.';
    notifyListeners();
  }

  void toggleAutoHint() {
    isAutoHint = !isAutoHint;
    if (isAutoHint && _shown.isMyTurnToAct) message = _hintText();
    notifyListeners();
  }

  void toggleCardGuide() {
    isCardGuide = !isCardGuide;
    notifyListeners();
  }

  String? _hintText() {
    final advice = _advisor.advise(_shown);
    return advice == null
        ? null
        : 'Hint: ${advice.summary}. ${advice.reasons.join(' ')}';
  }

  void _arrived(PlayerViewDto view) {
    // Nobody is there to press Continue: follow the game as it goes.
    if (isAutopilot) {
      _buffered.clear();
      return _show(view);
    }
    if (_isResultFrame(_shown)) {
      _buffered.add(view);
    } else {
      _show(view);
    }
  }

  void _show(PlayerViewDto view) {
    if (view.phase is! BuryPhaseViewDto) burySelection.clear();
    _shown = view;
    if (isAutoHint && view.isMyTurnToAct) message = _hintText();
    notifyListeners();
  }

  bool _isResultFrame(PlayerViewDto view) => switch (view.phase) {
    AllPassPhaseViewDto() ||
    TrickResultPhaseViewDto() ||
    HandResultPhaseViewDto() ||
    LeasterResultPhaseViewDto() => true,
    PickPhaseViewDto() ||
    BuryPhaseViewDto() ||
    StealPhaseViewDto() ||
    TrickPlayPhaseViewDto() ||
    GameResultPhaseViewDto() => false,
  };

  @override
  void dispose() {
    _views.cancel();
    _statuses.cancel();
    _seatWatch.cancel();
    _observerWatch.cancel();
    _clockWatch.cancel();
    _ticker?.cancel();
    _client.close();
    super.dispose();
  }
}
