import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'feedback_sender.interface.dart';
import 'second_look.interface.dart';
import 'game_client.interface.dart';
import 'hand_reviews.interface.dart';
import 'refusal_text.dart';
import 'refusal_text.interface.dart';
import 'settings_store.interface.dart';
import 'table_events.dart';
import 'version.dart';

/// Paces the game for a person. Every snapshot is queued and shown in turn.
/// Only new cards on the table are paced, each at the player's own choice:
/// a played card stays up [cardSeconds] before the next one shows; a
/// finished trick stays up [trickSeconds] (or until [proceed]). Picks,
/// passes and the player's own decisions show at once; a settled hand
/// waits for [proceed].
class TableController extends ChangeNotifier {
  TableController(
    this._client,
    this._advisor, {
    this.tableCode,
    this.inviteParameter = 't',
    this.isObserving = false,
    this.timeScale = 1,
    this.pace,
    this.feedback,
    this.secondLook,
    this.handReviews,
    this.thinker,
    this.thinkFor = const Duration(seconds: 5),
    this.codec = const ProtocolCodec(),
    this.refusalText = const RefusalText(TrumpEvaluator(TrumpOrders.spitzer)),
    bool areHelpsAllowed = true,
    this.isReview = false,
  }) : areHelpsAllowed = areHelpsAllowed && !isReview,
       _shown = _client.view {
    _remember(_shown);
    _loadPace();
    _noteDeal(_shown);
    _notePiles(_shown);
    _arm();
    _declineStealUnlessAsked(_shown);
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

  /// Where finished hands can be looked back through, if anywhere.
  final IHandReviews? handReviews;

  /// The game on screen has finished a hand that can be reviewed.
  bool get canReviewHand =>
      handReviews != null && !isReview && _lastFinishedDeal > 0;

  /// The last deal played out on screen, which runs behind the game; 0 when
  /// none is.
  int get _lastFinishedDeal => switch (_shown.phase) {
    AllPassPhaseViewDto() ||
    HandResultPhaseViewDto() ||
    LeasterResultPhaseViewDto() ||
    GameResultPhaseViewDto() => _shown.dealNumber,
    PickPhaseViewDto() ||
    BuryPhaseViewDto() ||
    StealPhaseViewDto() ||
    TrickPlayPhaseViewDto() ||
    TrickResultPhaseViewDto() => _shown.dealNumber - 1,
  };

  /// The last hand finished on screen; null if it can't be had.
  Future<HandReviewDto?> reviewHand() async =>
      handReviews?.review(_lastFinishedDeal);

  /// Scales every pause; tests make it tiny.
  final double timeScale;

  /// How long each card played by someone else stays up before the next
  /// one shows, a setting for this player.
  double cardSeconds = 1.5;

  /// How long a finished trick stays up to be looked at; null keeps it up
  /// until the player moves on. A setting for this player.
  double? trickSeconds = 3;

  /// Where this player's own settings (pace, helps) are kept between
  /// tables, if anywhere.
  final ISettingsStore? pace;

  void _loadPace() {
    final saved = pace?.load();
    if (saved == null) return;
    try {
      final m = jsonDecode(saved) as Map<String, Object?>;
      if (m['card'] case final num card) cardSeconds = card.toDouble();
      if (m['event'] case final num event) eventSeconds = event.toDouble();
      if (m.containsKey('trick')) {
        trickSeconds = (m['trick'] as num?)?.toDouble();
      }
      bool on(String key, bool fallback) =>
          m[key] is bool ? m[key]! as bool : fallback;
      isStealOffered = on('stealOffered', isStealOffered);
      isAutoHint = on('autoHint', isAutoHint);
      isSecondLook = on('secondLook', isSecondLook);
      isCardGuide = on('cardGuide', isCardGuide);
      isIllegalDimmed = on('dimIllegal', isIllegalDimmed);
      _isCardTracker = on('cardTracker', _isCardTracker);
      _isTrumpCount = on('trumpCount', _isTrumpCount);
      _isHandPoints = on('handPoints', _isHandPoints);
    } on Object {
      // Unreadable: keep the defaults.
    }
  }

  /// Keeps every setting this player chose for their next table: the pace
  /// and each help they switched on.
  void _savePace() => pace?.save(
    jsonEncode({
      'card': cardSeconds,
      'trick': trickSeconds,
      'event': eventSeconds,
      'stealOffered': isStealOffered,
      'autoHint': isAutoHint,
      'secondLook': isSecondLook,
      'cardGuide': isCardGuide,
      'dimIllegal': isIllegalDimmed,
      'cardTracker': _isCardTracker,
      'trumpCount': _isTrumpCount,
      'handPoints': _isHandPoints,
    }),
  );

  void setCardSeconds(double seconds) {
    cardSeconds = seconds;
    _savePace();
    notifyListeners();
  }

  void setTrickSeconds(double? seconds) {
    trickSeconds = seconds;
    _savePace();
    if (_shown.phase is TrickResultPhaseViewDto) {
      _isHeld = _dwell(_shown) == null;
      _schedule();
    }
    notifyListeners();
  }

  /// A finished trick waits for the player to move on.
  bool get isPausedAfterTrick => trickSeconds == null;

  Timer? _stepTimer;

  /// The shown frame waits for [proceed].
  bool _isHeld = false;

  /// Be asked whether to steal the blind; otherwise it is declined for this
  /// player at once, the house default. A setting for this player.
  bool isStealOffered = false;

  void toggleStealOffers() {
    isStealOffered = !isStealOffered;
    _savePace();
    notifyListeners();
  }

  void _declineStealUnlessAsked(PlayerViewDto view) {
    if (isStealOffered || isReview || isWatching || !view.isMyTurnToAct) {
      return;
    }
    if (view.phase is StealPhaseViewDto) {
      unawaited(act(DeclineStealCommandDto(view.id)));
    }
  }

  /// How long [view]'s animation runs, in milliseconds: nothing that
  /// follows, not even this player's own move, interrupts it.
  int _animation(PlayerViewDto view) {
    if (!identical(view, _shown)) return 0;
    if (_isEventFrame) return eventMilliseconds;
    if (_isDealFrame) return dealMilliseconds;
    // A card arriving in the trick slides in.
    if (_isCardFrame) return cardSlideMilliseconds;
    return 0;
  }

  /// The frame on screen brought a new card onto the table.
  bool _isCardFrame = false;

  static int _cardsOnTable(PlayerViewDto view) =>
      view.opponents.where((o) => o.cardPlayed != null).length +
      switch (view.phase) {
        TrickPlayPhaseViewDto(:final trick) =>
          trick.where((c) => c.playerId == view.id).length,
        TrickResultPhaseViewDto() => 1,
        _ => 0,
      };

  /// How long a played card takes to slide into the trick.
  static const cardSlideMilliseconds = 350;

  /// How long [view] stays up before the next queued snapshot, in
  /// milliseconds; null to wait for [proceed]. Never shorter than its
  /// animation, whoever is to act.
  int? _dwell(PlayerViewDto view) {
    final normal = _normalDwell(view);
    if (normal == null) return null;
    final animation = _animation(view);
    return normal > animation ? normal : animation;
  }

  int? _normalDwell(PlayerViewDto view) => switch (view.phase) {
    HandResultPhaseViewDto() || LeasterResultPhaseViewDto() => null,
    TrickResultPhaseViewDto() => switch (trickSeconds) {
      null => null,
      final s => (s * 1000).round(),
    },
    // A passed-out deal: the same look as a finished trick.
    AllPassPhaseViewDto() => ((trickSeconds ?? 3) * 1000).round(),
    TrickPlayPhaseViewDto() when !view.isMyTurnToAct =>
      (cardSeconds * 1000).round(),
    PickPhaseViewDto() ||
    BuryPhaseViewDto() ||
    StealPhaseViewDto() ||
    TrickPlayPhaseViewDto() ||
    GameResultPhaseViewDto() => 0,
  };

  /// When the shown frame went up.
  DateTime _shownAt = DateTime.now();

  /// Starts the shown frame's stay.
  void _arm() {
    _stepTimer?.cancel();
    _stepTimer = null;
    _shownAt = DateTime.now();
    _isHeld = _dwell(_shown) == null;
    _isReleased = false;
  }

  /// The player moved on before anything had arrived to move on to.
  bool _isReleased = false;

  /// Shows the next queued snapshot once the shown frame has had its stay.
  void _schedule() {
    if (_isReleased && _buffered.isNotEmpty) return _next();
    final dwell = _dwell(_shown);
    if (_stepTimer != null || _isHeld || dwell == null || _buffered.isEmpty) {
      return;
    }
    final gone = DateTime.now().difference(_shownAt).inMilliseconds;
    final left = (dwell * timeScale).round() - gone;
    if (left <= 0) return _next();
    _stepTimer = Timer(Duration(milliseconds: left), () {
      _stepTimer = null;
      _next();
    });
  }

  void _next() {
    if (_buffered.isEmpty) return;
    _show(_buffered.removeAt(0));
    _schedule();
  }

  final IGameClient _client;
  final IAdvisor _advisor;

  /// Online tables have a code to share; offline games do not.
  final String? tableCode;

  final List<PlayerViewDto> _buffered = [];

  /// Every snapshot that has arrived is on screen: none waits behind the
  /// one shown.
  bool get isCaughtUp => _buffered.isEmpty;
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

  /// The table has been left: late answers are ignored.
  var _isDisposed = false;

  /// The query parameter an invite link to this table carries its code
  /// in: `t` for a table anyone may join, `h` for a human ranked match,
  /// which only signed-in players join.
  final String inviteParameter;

  /// Hints, the card guide and "play for me" are offered. Off in the daily
  /// match, where the player is measured against the computer.
  final bool areHelpsAllowed;

  /// Reviewing one of the AI's decisions: no helps, which would give its
  /// choice away, but every trick so far, and the steal always offered,
  /// since the decision may be the steal.
  final bool isReview;

  /// The card guide is shown: this player keeps it on, and helps are
  /// allowed here.
  bool get showsCardGuide => areHelpsAllowed && isCardGuide;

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
    _savePace();
    notifyListeners();
  }

  void toggleTrumpCount() {
    _isTrumpCount = !_isTrumpCount;
    _savePace();
    notifyListeners();
  }

  void toggleHandPoints() {
    _isHandPoints = !_isHandPoints;
    _savePace();
    notifyListeners();
  }

  /// The cards picked so far for a bury.
  final Set<Card> burySelection = {};

  PlayerViewDto get view => _shown;

  /// Counts the deals this player has seen, so the screen can show each new
  /// deal arriving.
  int dealNumber = 0;
  String? _dealtHand;

  /// The latest big moment (a pick, a chop, a steal, the partner revealed,
  /// a big trick), and a count of them, so the screen shows each once.
  TableEvent? lastEvent;
  int eventNumber = 0;

  /// How long a big moment is shown, a setting for this player; the table
  /// waits for it.
  double eventSeconds = 3;

  int get eventMilliseconds => (eventSeconds * 1000).round();

  /// A starting length for a big moment's animation, before a player's own
  /// choice is read.
  static const defaultEventMilliseconds = 2800;

  void setEventSeconds(double seconds) {
    eventSeconds = seconds;
    _savePace();
    notifyListeners();
  }

  /// The frame on screen brought a big moment.
  bool _isEventFrame = false;

  void _noteEvent(PlayerViewDto before, PlayerViewDto after) {
    final event = eventBetween(before, after);
    _isEventFrame = event != null;
    if (event == null) return;
    lastEvent = event;
    eventNumber++;
  }

  /// How long the screen takes to show a new deal; the table waits for it.
  static const dealMilliseconds = 1700;

  /// The frame on screen started a new deal: it stays up while it is dealt.
  bool _isDealFrame = false;

  void _noteDeal(PlayerViewDto view) {
    _isDealFrame = false;
    if (view.phase is! PickPhaseViewDto) return;
    final hand = view.hand.map((c) => c.label).join(' ');
    if (hand == _dealtHand) return;
    _dealtHand = hand;
    dealNumber++;
    _isDealFrame = true;
  }

  bool get isHolding => (_isHeld && !_isReleased) || _stepTimer != null;

  /// Moves on from a held frame (a settled hand, or a trick the player
  /// keeps until they tap) to the next snapshot only. Nothing is skipped:
  /// what follows comes at the usual pace, each animation in full.
  void proceed() {
    _stepTimer?.cancel();
    _stepTimer = null;
    _isHeld = false;
    if (_buffered.isNotEmpty) {
      _show(_buffered.removeAt(0));
      return _schedule();
    }
    // Nothing yet to move on to: show whatever comes next at once.
    _isReleased = true;
    notifyListeners();
  }

  /// Dim the cards that may not be played, instead of letting the player
  /// find out: a setting for this player, off so that following suit is
  /// theirs to get right, as it is with real cards.
  bool isIllegalDimmed = false;

  void toggleIllegalDimmed() {
    isIllegalDimmed = !isIllegalDimmed;
    _savePace();
    notifyListeners();
  }

  /// Says why a card may not be played.
  final IRefusalText refusalText;

  /// The card this player last tried that may not be played, until the game
  /// moves on. Only this player ever knows of it.
  Card? refusedCard;

  /// How many wrong tries this player has made at the card now to be played.
  int refusals = 0;

  /// After a second wrong try, the cards that may be played are pointed out.
  bool get showsLegalCards => refusals >= 2;

  /// Plays [card], or if it may not be played keeps it and says why.
  Future<void> play(Card card) async {
    final phase = _shown.phase;
    if (phase is TrickPlayPhaseViewDto &&
        phase.trick.isNotEmpty &&
        !phase.legalCards.contains(card)) {
      refusedCard = card;
      refusals++;
      message = refusalText.text(card, lead: phase.trick.first.card);
      notifyListeners();
      return;
    }
    await act(PlayCardCommandDto(playerId: _shown.id, card: card));
  }

  void _forgetRefusals() {
    if (refusals == 0) return;
    refusedCard = null;
    refusals = 0;
    message = null;
  }

  /// Compares a move with the hint; without it, nothing is ever asked.
  final ISecondLook? secondLook;

  /// Ask "Are you sure?" before a move the hint would not make: a setting
  /// for this player, off until asked for.
  bool isSecondLook = false;

  void toggleSecondLook() {
    isSecondLook = !isSecondLook;
    doubted = null;
    _savePace();
    notifyListeners();
  }

  /// The move held back until the player says they are sure of it.
  CommandDto? doubted;

  void thinkAgain() {
    doubted = null;
    message = null;
    notifyListeners();
  }

  /// The player is sure: the move goes as it is.
  Future<void> playDoubted() async {
    final move = doubted;
    if (move != null) await _send(move);
  }

  bool _isDoubtful(CommandDto move) =>
      isSecondLook &&
      !(move is PlayCardCommandDto && move.card == _thoughtCard) &&
      areHelpsAllowed &&
      !isAutopilot &&
      (secondLook?.strays(move, _shown) ?? false);

  Future<void> act(CommandDto command) async {
    if (!_isDoubtful(command)) return _send(command);
    doubted = command;
    message = null;
    notifyListeners();
  }

  Future<void> _send(CommandDto command) async {
    _stopThinking();
    doubted = null;
    message = null;
    notifyListeners();
    // A move made during an animation waits for it to finish, then goes.
    final left =
        (_animation(_shown) * timeScale).round() -
        DateTime.now().difference(_shownAt).inMilliseconds;
    if (left > 0) await Future<void>.delayed(Duration(milliseconds: left));
    if (_isDisposed) return;
    final result = await _client.submit(command);
    if (_isDisposed) return;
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
    if (on && !areHelpsAllowed) return;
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
    doubted = null;
    message = null;
    notifyListeners();
  }

  void hint() {
    if (!areHelpsAllowed) {
      message = 'No hints in the daily match.';
      notifyListeners();
      return;
    }
    message =
        (isWatching ? null : _hintText()) ?? 'Nothing to decide right now.';
    notifyListeners();
  }

  /// Plays a card decision out many ways, for a second opinion on the hint;
  /// without it, none is offered.
  final IThinker? thinker;

  /// How long it may think. Slower phones try fewer ways in that time.
  final Duration thinkFor;

  /// Enough ways: more would rarely change the answer.
  static const _enoughDeals = 100;

  /// Longest it works before letting the screen draw and take taps.
  static const _workSlice = Duration(milliseconds: 12);

  bool isThinking = false;

  /// Changes whenever the thinking under way is no longer wanted.
  var _thinkingRound = 0;

  /// The card it settled on, which needs no "Are you sure?".
  Card? _thoughtCard;

  /// The hint as last shown: "Think harder" is offered beside it.
  String? _hint;

  bool get canThinkHarder {
    final phase = _shown.phase;
    return thinker != null &&
        areHelpsAllowed &&
        !isWatching &&
        !isAutopilot &&
        !isThinking &&
        message != null &&
        message == _hint &&
        _shown.isMyTurnToAct &&
        !_shown.isLeaster &&
        phase is TrickPlayPhaseViewDto &&
        phase.legalCards.length > 1;
  }

  void _stopThinking() {
    _thinkingRound++;
    if (isThinking) message = null;
    isThinking = false;
    _thoughtCard = null;
  }

  Future<void> thinkHarder() async {
    if (!canThinkHarder) return;
    final thought = thinker!.begin(_shown);
    if (thought == null) {
      message = 'These cards are equal: any of them will do.';
      notifyListeners();
      return;
    }
    _stopThinking();
    final round = _thinkingRound;
    isThinking = true;
    message = 'Thinking harder…';
    notifyListeners();
    final spent = Stopwatch()..start();
    while (spent.elapsed < thinkFor && thought.dealsTried < _enoughDeals) {
      // Lets the screen draw, and a tap or a new snapshot in.
      await Future<void>.delayed(Duration.zero);
      if (_isDisposed || round != _thinkingRound) return;
      final slice = Stopwatch()..start();
      do {
        thought.step();
      } while (slice.elapsed < _workSlice && thought.dealsTried < _enoughDeals);
    }
    isThinking = false;
    final advice = thought.advice;
    if (advice?.command case PlayCardCommandDto(:final card)) {
      _thoughtCard = card;
    }
    message = advice == null
        ? 'That took too long: no answer this time.'
        : '${advice.summary}. ${advice.reasons.join(' ')}';
    notifyListeners();
  }

  void toggleAutoHint() {
    isAutoHint = !isAutoHint;
    if (isAutoHint && _shown.isMyTurnToAct) message = _hintText();
    _savePace();
    notifyListeners();
  }

  void toggleCardGuide() {
    isCardGuide = !isCardGuide;
    _savePace();
    notifyListeners();
  }

  String? _hintText() {
    final advice = _advisor.advise(_shown);
    return _hint = advice == null
        ? null
        : 'Hint: ${advice.summary}. ${advice.reasons.join(' ')}';
  }

  /// Where feedback goes, if anywhere.
  final IFeedbackSender? feedback;

  /// Writes views as the wire does, for a feedback report.
  final IProtocolCodec codec;

  /// The latest snapshots this player was sent, for a feedback report.
  final List<PlayerViewDto> _recent = [];
  static const _recentKept = 60;

  void _remember(PlayerViewDto view) {
    _recent.add(view);
    if (_recent.length > _recentKept) _recent.removeAt(0);
  }

  /// Sends the player's feedback, with the game as they saw it: the view on
  /// screen, the latest moves, their settings and this app's version.
  Future<String?> sendFeedback({
    required List<String> tags,
    required String comment,
    HandReviewDto? review,
    int step = 0,
  }) async {
    final sender = feedback;
    if (sender == null) return null;
    return sender.send({
      'tags': tags,
      'comment': comment,
      'state': {
        'view': codec.encodeView(_shown),
        'recent': [for (final v in _recent) codec.encodeView(v)],
        if (review != null) 'reviewed': _reviewed(review, step),
        'tableCode': tableCode,
        'isObserving': isObserving,
        'settings': {
          'cardSeconds': cardSeconds,
          'trickSeconds': trickSeconds,
          'isStealOffered': isStealOffered,
          'isAutoHint': isAutoHint,
          'isSecondLook': isSecondLook,
          'isCardGuide': isCardGuide,
          'isIllegalDimmed': isIllegalDimmed,
          'isAutopilot': isAutopilot,
          'showsCardTracker': showsCardTracker,
          'showsTrumpCount': showsTrumpCount,
          'showsHandPoints': showsHandPoints,
        },
        'appVersion': webAppVersion,
        'appBuild': webAppBuild,
      },
    });
  }

  /// The hand a comment is about: every card dealt, every move, and the
  /// step on screen with what the AI said there.
  Map<String, Object?> _reviewed(HandReviewDto review, int step) {
    Object? moved(CommandDto? move) =>
        move == null ? null : codec.encodeCommand(move);
    final at = review.steps[step];
    return {
      'step': step,
      'dealt': [
        for (final hand in review.steps.first.hands)
          {
            'seat': hand.playerId.value,
            'cards': [for (final c in hand.cards) codec.encodeCard(c)],
          },
      ],
      'blind': [for (final c in review.steps.first.blind) codec.encodeCard(c)],
      'dealer': review.steps.first.dealerId?.value,
      'moves': [
        for (final (i, s) in review.steps.indexed)
          if (s.move case final move?)
            {'step': i, 'seat': _actor(move).value, 'command': moved(move)},
      ],
      'ai': moved(at.aiChoice),
      'isAsAi': at.isAsAi,
      'summary': at.summary,
      'reasons': at.reasons,
    };
  }

  static PlayerId _actor(CommandDto move) => switch (move) {
    PassCommandDto(:final playerId) ||
    PickCommandDto(:final playerId) ||
    BuryCommandDto(:final playerId) ||
    StealCommandDto(:final playerId) ||
    DeclineStealCommandDto(:final playerId) ||
    PlayCardCommandDto(:final playerId) => playerId,
  };

  void _arrived(PlayerViewDto view) {
    _remember(view);
    // Nobody is there to press Continue: follow the game as it goes.
    if (isAutopilot) {
      _buffered.clear();
      return _show(view);
    }
    _buffered.add(view);
    _schedule();
  }

  /// Each player's trick pile this hand, with the card points in it: a
  /// player with no entry has taken no trick. Kept through the frames that
  /// carry no trick history (a finished trick), cleared at a new deal.
  Map<PlayerId, int> pilePoints = const {};

  void _notePiles(PlayerViewDto view) {
    switch (view.phase) {
      case TrickPlayPhaseViewDto(:final history):
        final piles = <PlayerId, int>{};
        for (final t in history) {
          piles[t.winnerId] = (piles[t.winnerId] ?? 0) + t.points;
        }
        pilePoints = piles;
      case PickPhaseViewDto() || AllPassPhaseViewDto():
        pilePoints = const {};
      case _:
    }
  }

  void _show(PlayerViewDto view) {
    _isCardFrame =
        view.phase is TrickPlayPhaseViewDto &&
        _cardsOnTable(view) > _cardsOnTable(_shown);
    _noteEvent(_shown, view);
    _noteDeal(view);
    _notePiles(view);
    if (view.phase is! BuryPhaseViewDto) burySelection.clear();
    _forgetRefusals();
    doubted = null;
    _stopThinking();
    _shown = view;
    _arm();
    _declineStealUnlessAsked(view);
    if (areHelpsAllowed && isAutoHint && view.isMyTurnToAct) {
      message = _hintText();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _views.cancel();
    _statuses.cancel();
    _seatWatch.cancel();
    _observerWatch.cancel();
    _clockWatch.cancel();
    _ticker?.cancel();
    _stepTimer?.cancel();
    _client.close();
    super.dispose();
  }
}
