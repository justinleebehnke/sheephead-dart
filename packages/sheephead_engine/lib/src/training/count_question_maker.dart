import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// "What does this hand count?" (C.6d): the AI's pick count, in a seat.
/// The count is the AI's, so this lesson changes as the AI is refined.
class CountQuestionMaker implements IChoiceQuestionMaker {
  const CountQuestionMaker(this._deck, this._counter, this._shuffler);

  final List<Card> _deck;
  final IPickCounter _counter;
  final IShuffler _shuffler;

  static const _seatNames = [
    'first to choose',
    'second to choose',
    'third to choose',
    'the dealer',
  ];

  @override
  List<ChoiceQuestion> make(int count) => [
    for (var i = 0; i < count; i++) _ask(i % 4),
  ];

  ChoiceQuestion _ask(int seat) {
    final hand = _shuffler.shuffle(_deck).sublist(0, 6);
    final values = [for (final c in hand) _counter.value(c, seat)];
    final total = values.fold(0, (s, v) => s + v);
    final options = _shuffler.shuffle([
      total,
      ..._shuffler
          .shuffle([-5, -2, -1, 1, 2, 4, 5])
          .take(3)
          .map((d) => total + d),
    ]);
    final parts = [
      for (var i = 0; i < hand.length; i++) '${hand[i].label} ${values[i]}',
    ];
    return (
      rows: [(label: 'You are ${_seatNames[seat]}', cards: hand)],
      prompt: 'What does this hand count?',
      options: [for (final o in options) '$o'],
      answers: {options.indexOf(total)},
      why:
          '${parts.join(' · ')} = $total; '
          '${_seatNames[seat]} picks at ${_counter.need(seat)}. '
          '${_counter.scale()}',
    );
  }
}
