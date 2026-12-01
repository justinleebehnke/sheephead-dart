import 'card_play_rules.interface.dart';
import 'event.dart';
import 'game_config.dart';
import 'lay_down_judge.interface.dart';
import 'master_game_state.dart';
import 'seat_order.interface.dart';
import 'trick_auto_player.interface.dart';
import 'trick_play.dart';

/// Plays a trick for the table when nothing about it is left to decide: the
/// last trick (one card each), or every trick once someone lays down. Each
/// player plays their first legal card; the result cannot depend on it.
class TrickAutoPlayer implements ITrickAutoPlayer {
  const TrickAutoPlayer(
    this._config,
    this._playRules,
    this._judge,
    this._order,
  );

  final GameConfig _config;
  final ICardPlayRules _playRules;
  final ILayDownJudge _judge;
  final ISeatOrder _order;

  @override
  TrickAutoPlayedEvent? next(MasterGameState state) {
    final taken = state.completedTricks.length;
    if (taken >= _config.handSize) return null;
    final layingDown = _config.isAutoLayDown ? _judge.layingDown(state) : null;
    final isLastTrick =
        _config.isLastTrickAutoPlayed && taken == _config.handSize - 1;
    if (layingDown == null && !isLastTrick) return null;
    return TrickAutoPlayedEvent(
      plays: _trick(state),
      layingDownIndex: layingDown,
    );
  }

  List<TrickPlay> _trick(MasterGameState state) {
    final plays = <TrickPlay>[];
    var seat = state.completedTricks.last.winnerIndex;
    for (var i = 0; i < _config.playerCount; i++) {
      if (i > 0) seat = _order.next(seat, dealer: state.dealerIndex);
      final card = _playRules.legalCards(state.hands[seat], plays).first;
      plays.add(TrickPlay(playerIndex: seat, card: card));
    }
    return plays;
  }
}
