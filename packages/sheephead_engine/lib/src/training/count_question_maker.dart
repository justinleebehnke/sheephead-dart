import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// "What does this hand count?" (C.6d): the AI's pick count, in a seat.
/// Every fifth hand holds the partner card, which is left out of the count.
/// The count is the AI's, so this lesson changes as the AI is refined.
class CountQuestionMaker implements IChoiceQuestionMaker {
  const CountQuestionMaker(
    this._deck,
    this._partnerCard,
    this._counter,
    this._sorter,
    this._shuffler,
  );

  final List<Card> _deck;
  final Card _partnerCard;
  final IPickCounter _counter;
  final IHandSorter _sorter;
  final IShuffler _shuffler;

  static const _seatNames = [
    'first to choose',
    'second to choose',
    'third to choose',
    'the dealer',
  ];

  @override
  List<ChoiceQuestion> make(int count) => [
    for (var i = 0; i < count; i++) _ask(i % 4, isPartnerCardHeld: i % 5 == 2),
  ];

  ChoiceQuestion _ask(int seat, {required bool isPartnerCardHeld}) {
    final dealt = _shuffler.shuffle(_deck);
    final hand = isPartnerCardHeld
        ? _sorter.sort([
            _partnerCard,
            ...dealt.where((c) => c != _partnerCard).take(5),
          ])
        : _sorter.sort(dealt.sublist(0, 6));
    final total = hand.fold(0, (s, c) => s + _counter.value(c));
    final options = _shuffler.shuffle([
      total,
      ..._shuffler
          .shuffle([-5, -2, -1, 1, 2, 4, 5])
          .take(3)
          .map((d) => total + d),
    ]);
    return (
      rows: [(label: 'You are ${_seatNames[seat]}', cards: hand)],
      prompt: 'What does this hand count?',
      options: [for (final o in options) '$o'],
      answers: {options.indexOf(total)},
      why:
          'Your count: ${_counter.workings(hand)} = $total; '
          '${_seatNames[seat]} picks at ${_counter.need(seat, hand)}'
          '${hand.contains(_partnerCard) ? ' holding the ${_partnerCard.label}' : ''}.',
    );
  }
}
