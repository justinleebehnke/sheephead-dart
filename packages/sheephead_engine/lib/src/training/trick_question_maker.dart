import '../card.dart';
import '../card_play_rules.interface.dart';
import '../shuffler.interface.dart';
import '../trick_play.dart';
import '../trick_resolver.interface.dart';
import '../trump_evaluator.interface.dart';
import 'trick_question.dart';
import 'trick_question_maker.interface.dart';

/// Deals four hands of 2 to 6 cards (a trick from any point in the hand)
/// and plays a legal, random trick from them, keeping a mix of every
/// [TrickReason] (the lead holding alone most of all).
class TrickQuestionMaker implements ITrickQuestionMaker {
  const TrickQuestionMaker(
    this._deck,
    this._rules,
    this._resolver,
    this._trump,
    this._shuffler,
  );

  final List<Card> _deck;
  final ICardPlayRules _rules;
  final ITrickResolver _resolver;
  final ITrumpEvaluator _trump;
  final IShuffler _shuffler;

  static const _players = 4;
  static const _minHand = 2;
  static const _maxHand = 6;
  static const _maxDeals = 20000;

  @override
  List<TrickQuestion> make(int count) {
    final reasons = TrickReason.values;
    final quota = {
      for (var i = 0; i < reasons.length; i++)
        reasons[i]:
            count ~/ reasons.length + (i < count % reasons.length ? 1 : 0),
    };
    final questions = <TrickQuestion>[];
    for (var deal = 0; deal < _maxDeals && questions.length < count; deal++) {
      final handSize = _minHand + deal % (_maxHand - _minHand + 1);
      final question = _play(_shuffler.shuffle(_deck), handSize);
      if (quota[question.reason]! > 0) {
        quota[question.reason] = quota[question.reason]! - 1;
        questions.add(question);
      }
    }
    return _shuffler.shuffle(questions);
  }

  TrickQuestion _play(List<Card> cards, int handSize) {
    final trick = <TrickPlay>[];
    for (var seat = 0; seat < _players; seat++) {
      final hand = cards.sublist(seat * handSize, (seat + 1) * handSize);
      final legal = _shuffler.shuffle(_rules.legalCards(hand, trick));
      trick.add(TrickPlay(playerIndex: seat, card: legal.first));
    }
    final played = [for (final play in trick) play.card];
    final winner = _resolver.winner(trick);
    return (
      cards: played,
      leader: _shuffler.shuffle([0, 1, 2, 3]).first,
      winner: winner,
      reason: _reason(played, winner),
    );
  }

  TrickReason _reason(List<Card> played, int winner) {
    final lead = played.first;
    if (_trump.isTrump(lead)) return TrickReason.trumpLed;
    if (_trump.isTrump(played[winner])) return TrickReason.trumped;
    final followed = played
        .skip(1)
        .any((c) => !_trump.isTrump(c) && c.suit == lead.suit);
    return followed ? TrickReason.highestOfSuit : TrickReason.nobodyFollowed;
  }
}
