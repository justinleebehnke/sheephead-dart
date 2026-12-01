import 'card.dart';
import 'game_config.dart';
import 'lay_down_judge.interface.dart';
import 'master_game_state.dart';
import 'trick_resolver.interface.dart';
import 'trump_evaluator.interface.dart';

/// A player lays down when no order of play can take a trick from them.
/// Certainty is judged only from what they have seen: the cards played,
/// their own hand, and the bury if they buried it — never other hands.
///
/// On lead, every card they hold must beat every card still out (winning
/// keeps the lead). Off lead, every card must be a trump above every trump
/// still out, since only that wins whatever is led.
class LayDownJudge implements ILayDownJudge {
  const LayDownJudge(this._config, this._resolver, this._trump);

  final GameConfig _config;
  final ITrickResolver _resolver;
  final ITrumpEvaluator _trump;

  @override
  int? layingDown(MasterGameState state) {
    final leader = state.completedTricks.last.winnerIndex;
    for (var seat = 0; seat < state.hands.length; seat++) {
      if (_isCertain(state, seat, isOnLead: seat == leader)) return seat;
    }
    return null;
  }

  bool _isCertain(MasterGameState state, int seat, {required bool isOnLead}) {
    final hand = state.hands[seat];
    if (hand.isEmpty) return false;
    final out = _stillOut(state, seat);
    return hand.every(
      (mine) =>
          (isOnLead || _trump.isTrump(mine)) &&
          out.every((theirs) => !_resolver.beats(theirs, mine, mine)),
    );
  }

  /// The cards [seat] has not seen.
  Set<Card> _stillOut(MasterGameState state, int seat) =>
      {..._config.deckComposition.cards}..removeAll([
        for (final trick in state.completedTricks)
          for (final play in trick.plays) play.card,
        ...state.hands[seat],
        if (seat == state.pickerIndex) ...state.buriedCards,
      ]);
}
