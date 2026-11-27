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
  TableController(this._client, this._advisor, {this.tableCode})
    : _shown = _client.view {
    _views = _client.views.listen(_arrived);
    _statuses = _client.status.listen((s) {
      connection = s;
      notifyListeners();
    });
    _seatWatch = _client.seats.listen((s) {
      seats = s;
      notifyListeners();
    });
  }

  final IGameClient _client;
  final IAdvisor _advisor;

  /// Online tables have a code to share; offline games do not.
  final String? tableCode;

  final List<PlayerViewDto> _buffered = [];
  late final StreamSubscription<PlayerViewDto> _views;
  late final StreamSubscription<String?> _statuses;
  late final StreamSubscription<List<TableSeatDto>> _seatWatch;

  /// Who sits where, at an online table.
  List<TableSeatDto> seats = const [];
  PlayerViewDto _shown;

  /// The last refusal or hint, shown until the next action.
  String? message;

  /// A connection problem, or null.
  String? connection;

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
    final advice = _advisor.advise(_shown);
    message = advice == null
        ? 'Nothing to decide right now.'
        : 'Hint: ${advice.summary}. ${advice.reasons.join(' ')}';
    notifyListeners();
  }

  void _arrived(PlayerViewDto view) {
    if (_isResultFrame(_shown)) {
      _buffered.add(view);
    } else {
      _show(view);
    }
  }

  void _show(PlayerViewDto view) {
    if (view.phase is! BuryPhaseViewDto) burySelection.clear();
    _shown = view;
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
    _client.close();
    super.dispose();
  }
}
