import '../game_observer.interface.dart';
import '../game_session.interface.dart';
import '../phase_view.dto.dart';
import '../player_id.dart';
import 'sheephead_ai.interface.dart';

/// Seats an AI at the table: whenever the game shows a state in which this
/// player must act, it asks the AI and submits the answer. Result frames are
/// ignored — an AI never pauses.
class AiPlayer implements IGameObserver {
  const AiPlayer(this._session, this._id, this._ai);

  final IGameSession _session;
  final PlayerId _id;
  final ISheepheadAi _ai;

  @override
  void onChanged() {
    final view = _session.viewFor(_id);
    if (!view.isMyTurnToAct) return;
    switch (view.phase) {
      case PickPhaseViewDto():
        _session.submit(_ai.decidePick(view));
      case BuryPhaseViewDto():
        _session.submit(_ai.decideBury(view));
      case StealPhaseViewDto():
        _session.submit(_ai.declareSteal(view));
      case TrickPlayPhaseViewDto():
        _session.submit(_ai.decidePlay(view));
      case AllPassPhaseViewDto() ||
          TrickResultPhaseViewDto() ||
          HandResultPhaseViewDto() ||
          LeasterResultPhaseViewDto() ||
          GameResultPhaseViewDto():
        break;
    }
  }
}
