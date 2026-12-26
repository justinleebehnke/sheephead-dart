import '../card.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// Leading (C.15), classic play: the picker leads trump, to pull the
/// defenders' trump; a defender leads fail, to make the picker spend trump.
class LeadQuestionMaker implements IChoiceQuestionMaker {
  const LeadQuestionMaker(
    this._deck,
    this._trump,
    this._sorter,
    this._shuffler,
  );

  final List<Card> _deck;
  final ITrumpEvaluator _trump;
  final IHandSorter _sorter;
  final IShuffler _shuffler;

  static const _maxDeals = 5000;

  @override
  List<ChoiceQuestion> make(int count) {
    final questions = <ChoiceQuestion>[];
    for (var deal = 0; deal < _maxDeals && questions.length < count; deal++) {
      final hand = _sorter.sort(_shuffler.shuffle(_deck).sublist(0, 6));
      final trump = hand.where(_trump.isTrump).length;
      if (trump == 0 || trump == 6) continue;
      final isPicker = questions.length.isEven;
      questions.add((
        rows: [(label: 'Your hand', cards: hand)],
        prompt: isPicker
            ? 'You picked, and you lead the first trick. What would you lead?'
            : 'You are a defender on lead. What would you lead?',
        options: [for (final c in hand) c.label],
        answers: {
          for (var i = 0; i < hand.length; i++)
            if (_trump.isTrump(hand[i]) == isPicker) i,
        },
        why: isPicker
            ? 'Classic play: the picker leads trump, to pull the defenders\' '
                  'trump so the picking side\'s fail cards are safe later.'
            : 'Classic play: a defender leads fail, so the picker has to '
                  'spend trump to win it.',
      ));
    }
    return questions;
  }
}
