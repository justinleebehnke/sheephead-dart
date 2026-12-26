import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';
import 'fast_rules.interface.dart';

/// Pick or pass by counting trumps, the first picking lesson. Half picks,
/// half passes, all close to the line, and every fifth hand holds the
/// partner card. Hands where the AI's count disagrees with the fast rule
/// are never asked: they belong to advanced picking.
class PickFastQuestionMaker implements IChoiceQuestionMaker {
  const PickFastQuestionMaker(
    this._deck,
    this._partnerCard,
    this._rules,
    this._counter,
    this._sorter,
    this._shuffler,
  );

  final List<Card> _deck;
  final Card _partnerCard;
  final IFastRules _rules;
  final IPickCounter _counter;
  final IHandSorter _sorter;
  final IShuffler _shuffler;

  static const _maxDeals = 50000;
  static const _seatNames = [
    'first to choose',
    'second to choose',
    'third to choose',
    'the dealer',
  ];

  @override
  List<ChoiceQuestion> make(int count) => _shuffler.shuffle([
    for (var i = 0; i < count; i++)
      ?_ask(isPick: i.isEven, isPartnerCardHeld: i % 5 == 0),
  ]);

  ChoiceQuestion? _ask({
    required bool isPick,
    required bool isPartnerCardHeld,
  }) {
    for (var deal = 0; deal < _maxDeals; deal++) {
      final hand = _sorter.sort(_shuffler.shuffle(_deck).sublist(0, 6));
      final seat = _shuffler.shuffle([0, 1, 2, 3]).first;
      if (hand.contains(_partnerCard) != isPartnerCardHeld) continue;
      if (_rules.isPick(seat, hand) != isPick) continue;
      final total = hand.fold(0, (s, c) => s + _counter.value(c));
      if ((total >= _counter.need(seat, hand)) != isPick) continue;
      final gap = _rules.trumpsToPick(hand) - _rules.trumpsNeeded(seat, hand);
      if (gap.abs() > 1) continue;
      return _question(hand, seat, isPick);
    }
    return null;
  }

  ChoiceQuestion _question(List<Card> hand, int seat, bool isPick) {
    final trumps = _rules.trumpsToPick(hand);
    final hasPartnerCard = hand.contains(_partnerCard);
    final name = _seatNames[seat];
    return (
      rows: [(label: 'You are $name', cards: hand)],
      prompt: 'Count your trumps: pick or pass?',
      options: const ['Pick', 'Pass'],
      answers: {isPick ? 0 : 1},
      why:
          'You have $trumps trumps'
          '${hasPartnerCard ? ' besides the ${_partnerCard.label}' : ''}. '
          '${name[0].toUpperCase()}${name.substring(1)} picks with '
          '${_rules.trumpsNeeded(seat, hand)}'
          '${hasPartnerCard ? ' others: with the ${_partnerCard.label} you '
                    'would play alone' : ''}.',
    );
  }
}
