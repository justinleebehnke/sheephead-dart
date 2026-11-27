import 'card.dart';
import 'card_play_rules.interface.dart';
import 'trick_play.dart';
import 'trump_evaluator.interface.dart';

/// Follow what was led if you can: trump on a trump lead, the led fail suit on
/// a fail lead. With nothing to follow with, any card may be played.
class FollowSuitRules implements ICardPlayRules {
  const FollowSuitRules(this._trump);

  final ITrumpEvaluator _trump;

  @override
  List<Card> legalCards(List<Card> hand, List<TrickPlay> trick) {
    if (trick.isEmpty) return hand;
    final lead = trick.first.card;
    final following = [
      for (final card in hand)
        if (_follows(card, lead)) card,
    ];
    return following.isEmpty ? hand : following;
  }

  bool _follows(Card card, Card lead) {
    if (_trump.isTrump(lead)) return _trump.isTrump(card);
    return !_trump.isTrump(card) && card.suit == lead.suit;
  }
}
