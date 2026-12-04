import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'game_client.interface.dart';

/// A hand watched from one seat for a review: the AI makes the seat's
/// choices until its [_decision]-th (from 0), which is the reviewer's.
/// Their choice is caught, not played: the review is about that one
/// decision, so the game stays there. Nothing the reviewer does before it
/// counts.
class ReviewGameClient implements IGameClient, IGameObserver {
  ReviewGameClient(this._session, this._seat, this._ai, this._decision) {
    _session.addObserver(this);
  }

  final IGameSession _session;
  final PlayerId _seat;
  final ISheepheadAi _ai;
  final int _decision;
  var _made = 0;
  final _choice = Completer<CommandDto>();
  final _views = StreamController<PlayerViewDto>.broadcast(sync: true);

  /// The reviewer's choice at the decision.
  Future<CommandDto> get decided => _choice.future;

  @override
  PlayerViewDto get view => _session.viewFor(_seat);

  @override
  Stream<PlayerViewDto> get views => _views.stream;

  @override
  void onChanged() {
    final view = this.view;
    _views.add(view);
    if (!view.isMyTurnToAct || _made >= _decision) return;
    final command = switch (view.phase) {
      PickPhaseViewDto() => _ai.decidePick(view),
      BuryPhaseViewDto() => _ai.decideBury(view),
      StealPhaseViewDto() => _ai.declareSteal(view),
      TrickPlayPhaseViewDto() => _ai.decidePlay(view),
      _ => null,
    };
    if (command == null) return;
    _made++;
    _session.submit(command);
  }

  @override
  Future<CommandResultDto> submit(CommandDto command) async {
    if (_made < _decision) {
      return const Rejected('Watch: your decision is coming.');
    }
    if (_choice.isCompleted) return const Rejected('You have chosen.');
    _choice.complete(command);
    return const Accepted();
  }

  @override
  Stream<String?> get status => const Stream.empty();

  @override
  Stream<List<TableSeatDto>> get seats => const Stream.empty();

  @override
  Stream<List<String>> get observers => const Stream.empty();

  @override
  Stream<TurnClockDto?> get turnClock => const Stream.empty();

  @override
  Future<CommandResultDto> askMoreTime() async =>
      const Rejected('There is no turn timer in a review.');

  @override
  Future<CommandResultDto> seatAi(int seat) async =>
      const Rejected('Computer players are already in every other seat.');

  @override
  Future<CommandResultDto> setAutopilot({required bool on}) async =>
      const Rejected('The decision is yours to make.');

  @override
  void close() {
    _session.removeObserver(this);
    _views.close();
  }
}
