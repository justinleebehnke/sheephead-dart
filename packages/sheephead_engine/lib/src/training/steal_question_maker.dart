import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';
import 'fast_rules.interface.dart';

/// Stealing the blind (C.17): take the steal or not, by the fast rule for
/// going alone. Half steals, half tempting hands to decline. The question
/// says which seat picked, since the AI's count needs more against an early
/// one; hands where that count disagrees with the fast rule are never asked.
class StealQuestionMaker implements IChoiceQuestionMaker {
  const StealQuestionMaker(
    this._deck,
    this._partnerCard,
    this._trump,
    this._rules,
    this._counter,
    this._sorter,
    this._shuffler,
  );

  final List<Card> _deck;
  final Card _partnerCard;
  final ITrumpEvaluator _trump;
  final IFastRules _rules;
  final IPickCounter _counter;
  final IHandSorter _sorter;
  final IShuffler _shuffler;

  static const _maxDeals = 50000;

  /// The fewest trumps in a hand to decline, so it is a real choice.
  static const _temptingTrumps = 4;
  static const _seatNames = ['first', 'second', 'third'];

  @override
  List<ChoiceQuestion> make(int count) => _shuffler.shuffle([
    for (var i = 0; i < count; i++) ?_ask(isSteal: i.isEven),
  ]);

  ChoiceQuestion? _ask({required bool isSteal}) {
    final pickerSeat = _shuffler.shuffle([0, 1, 2]).first;
    final name = _seatNames[pickerSeat];
    for (var deal = 0; deal < _maxDeals; deal++) {
      final hand = _shuffler.shuffle(_deck).sublist(0, 6);
      if (_rules.isAlone(hand) != isSteal) continue;
      final trumps = hand.where(_trump.isTrump).length;
      if (trumps < _temptingTrumps) continue;
      final total = hand.fold(0, (s, c) => s + _counter.stealValue(c));
      if ((total >= _counter.stealNeed(pickerSeat)) != isSteal) continue;
      return (
        rows: [(label: 'Your hand', cards: _sorter.sort(hand))],
        prompt:
            '${name[0].toUpperCase()}${name.substring(1)} seat picked. You '
            'are offered the steal. Take it?',
        options: const ['Steal', 'Decline'],
        answers: {isSteal ? 0 : 1},
        why: _why(hand, trumps, total, pickerSeat, isSteal),
      );
    }
    return null;
  }

  String _why(
    List<Card> hand,
    int trumps,
    int total,
    int pickerSeat,
    bool isSteal,
  ) {
    final reason = isSteal
        ? 'All six are trump, with the best one: steal.'
        : trumps < hand.length
        ? 'Only $trumps of your six are trump: decline.'
        : 'All six are trump, but the best one is missing: decline.';
    return '$reason By the full count you have $total; our AI steals at '
        '${_counter.stealNeed(pickerSeat)} when ${_seatNames[pickerSeat]} '
        'seat picked.'
        '${hand.contains(_partnerCard) ? ' The ${_partnerCard.label} counts '
                  '${_counter.stealValue(_partnerCard)} here, like any '
                  'jack: you are alone anyway.' : ''}';
  }
}
