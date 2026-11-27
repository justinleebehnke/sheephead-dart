import 'package:sheephead_engine/sheephead_engine.dart';

import 'all_pass_phase.dart';
import 'bury_phase.dart';
import 'bury_selection.dart';
import 'chop_phase.dart';
import 'game_phase.interface.dart';
import 'game_phase_factory.interface.dart';
import 'game_result_phase.dart';
import 'hand_result_phase.dart';
import 'leaster_result_phase.dart';
import 'pick_pass_phase.dart';
import 'steal_phase.dart';
import 'trick_play_phase.dart';
import 'trick_result_phase.dart';

/// Picks the screen for the phase the engine says the game is in. The bury
/// is the one decision that takes two screens (choose cards, then chop), so
/// the pending choice lives here and is handed to both.
class GamePhaseFactory implements IGamePhaseFactory {
  GamePhaseFactory(this._burySelection);

  final BurySelection _burySelection;

  @override
  IGamePhase create(PlayerViewDto view) {
    switch (view.phase) {
      case BuryPhaseViewDto():
        return _burySelection.cards != null
            ? ChopPhase(_burySelection, view.id)
            : BuryPhase(_burySelection, view.id);
      case PickPhaseViewDto():
        _burySelection.cards = null;
        return PickPassPhase(view.id);
      case AllPassPhaseViewDto():
        return AllPassPhase();
      case StealPhaseViewDto():
        _burySelection.cards = null;
        return StealPhase(view.id);
      case TrickPlayPhaseViewDto():
        _burySelection.cards = null;
        return TrickPlayPhase(view.id);
      case TrickResultPhaseViewDto():
        return TrickResultPhase();
      case HandResultPhaseViewDto():
        _burySelection.cards = null;
        return HandResultPhase();
      case LeasterResultPhaseViewDto():
        _burySelection.cards = null;
        return LeasterResultPhase();
      case GameResultPhaseViewDto():
        _burySelection.cards = null;
        return GameResultPhase();
    }
  }
}
