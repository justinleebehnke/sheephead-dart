import '../card.dart';
import '../card_play_rules.interface.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import '../trick_play.dart';
import '../trump_evaluator.interface.dart';
import 'follow_question.dart';
import 'follow_question_maker.interface.dart';

/// Deals random leads and hands (3 to 6 cards, as mid-hand) and keeps a mix
/// of every [FollowReason], so the traps come up every time.
class FollowQuestionMaker implements IFollowQuestionMaker {
  const FollowQuestionMaker(
    this._deck,
    this._rules,
    this._trump,
    this._sorter,
    this._shuffler,
  );

  final List<Card> _deck;
  final ICardPlayRules _rules;
  final ITrumpEvaluator _trump;
  final IHandSorter _sorter;
  final IShuffler _shuffler;

  static const _maxDeals = 20000;

  @override
  List<FollowQuestion> make(int count) {
    final reasons = FollowReason.values;
    // As even a share of each reason as [count] allows.
    final quota = {
      for (var i = 0; i < reasons.length; i++)
        reasons[i]:
            count ~/ reasons.length + (i < count % reasons.length ? 1 : 0),
    };
    final questions = <FollowQuestion>[];
    for (var deal = 0; deal < _maxDeals && questions.length < count; deal++) {
      final cards = _shuffler.shuffle(_deck);
      final hand = _sorter.sort(cards.sublist(1, 4 + deal % 4));
      final question = _ask(cards.first, hand);
      if (quota[question.reason]! > 0) {
        quota[question.reason] = quota[question.reason]! - 1;
        questions.add(question);
      }
    }
    return _shuffler.shuffle(questions);
  }

  FollowQuestion _ask(Card lead, List<Card> hand) {
    final legal = _rules.legalCards(hand, [
      TrickPlay(playerIndex: 0, card: lead),
    ]);
    return (lead: lead, hand: hand, legal: legal, reason: _reason(lead, hand));
  }

  FollowReason _reason(Card lead, List<Card> hand) {
    if (_trump.isTrump(lead)) {
      return hand.any(_trump.isTrump)
          ? FollowReason.followTrump
          : FollowReason.noTrump;
    }
    final hasSuit = hand.any((c) => !_trump.isTrump(c) && c.suit == lead.suit);
    final hasTrap = hand.any((c) => _trump.isTrump(c) && c.suit == lead.suit);
    return switch ((hasSuit, hasTrap)) {
      (true, true) => FollowReason.queenJackIsTrump,
      (true, false) => FollowReason.followSuit,
      (false, true) => FollowReason.onlyQueenJackOfSuit,
      (false, false) => FollowReason.noSuit,
    };
  }
}
