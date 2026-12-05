import '../card.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// Schmearing (C.16): your partner's card cannot be beaten, so give the
/// trick your most points (a fail card, if you have one worth giving).
class SchmearQuestionMaker implements IChoiceQuestionMaker {
  const SchmearQuestionMaker(this._deck, this._trump, this._shuffler);

  final List<Card> _deck;
  final ITrumpEvaluator _trump;
  final IShuffler _shuffler;

  static const _best = Card(Suit.clubs, Rank.queen);
  static const _maxDeals = 20000;

  @override
  List<ChoiceQuestion> make(int count) {
    final questions = <ChoiceQuestion>[];
    for (var deal = 0; deal < _maxDeals && questions.length < count; deal++) {
      final question = _ask(_shuffler.shuffle(_deck));
      if (question != null) questions.add(question);
    }
    return questions;
  }

  ChoiceQuestion? _ask(List<Card> cards) {
    final rest = [
      for (final c in cards)
        if (c != _best) c,
    ];
    final hand = rest.sublist(0, 5);
    final pool = rest.sublist(5);
    final fail = [
      for (final c in hand)
        if (!_trump.isTrump(c)) c,
    ];
    if (fail.isEmpty) return null;
    final leads = [
      for (final c in pool)
        if (!_trump.isTrump(c) && !fail.any((f) => f.suit == c.suit)) c,
    ];
    if (leads.isEmpty) return null;
    final lead = leads.first;
    final most = fail.map(_trump.cardPoints).reduce((a, b) => a > b ? a : b);
    if (most < 10) return null;
    return (
      rows: [
        (
          label: 'Left led, then your partner (the picker)',
          cards: [lead, _best],
        ),
        (label: 'Your hand', cards: hand),
      ],
      prompt:
          'You hold the J♦, so the picker is your partner. You have no '
          '${lead.suit.name}. What do you play?',
      options: [for (final c in hand) c.label],
      answers: {
        for (var i = 0; i < hand.length; i++)
          if (!_trump.isTrump(hand[i]) && _trump.cardPoints(hand[i]) == most) i,
      },
      why:
          'The Q♣ cannot be beaten, so this trick is your side\'s. Schmear: '
          'give it your most points, a fail card worth $most, and keep your '
          'trump for tricks you still have to win.',
    );
  }
}
