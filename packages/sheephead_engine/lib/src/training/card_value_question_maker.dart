import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// "What does this card count?": the AI's pick count, one card at a time.
/// Every fourth question is the J♦, whose value turns on the seat, so it
/// comes with its seat; any other card counts the same from every seat.
class CardValueQuestionMaker implements IChoiceQuestionMaker {
  const CardValueQuestionMaker(
    this._deck,
    this._partnerCard,
    this._counter,
    this._shuffler,
  );

  final List<Card> _deck;
  final Card _partnerCard;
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
    for (var i = 0; i < count; i++)
      i % 4 == 3
          ? _ask(_partnerCard, _shuffler.shuffle([0, 1, 2, 3]).first)
          : _ask(
              _shuffler.shuffle([
                for (final c in _deck)
                  if (c != _partnerCard) c,
              ]).first,
              null,
            ),
  ];

  ChoiceQuestion _ask(Card card, int? seat) {
    final value = _counter.value(card, seat ?? 0);
    final values = {
      for (final c in _deck)
        for (var s = 0; s < _seatNames.length; s++) _counter.value(c, s),
    }..remove(value);
    final options = _shuffler.shuffle([
      value,
      ..._shuffler.shuffle(values.toList()).take(3),
    ]);
    final label = seat == null ? 'Your card' : 'You are ${_seatNames[seat]}';
    return (
      rows: [
        (label: label, cards: [card]),
      ],
      prompt: 'What does this card count toward picking?',
      options: [for (final o in options) _signed(o)],
      answers: {options.indexOf(value)},
      why: card == _partnerCard
          ? 'The ${card.label} counts against you: pick with it and you '
                'play alone without telling anyone. A little at the ends '
                '(${_signed(_counter.value(card, 0))} first or as dealer), '
                'a lot in the middle (${_signed(_counter.value(card, 1))} '
                'second, ${_signed(_counter.value(card, 2))} third).'
          : _counter.scale(),
    );
  }

  static String _signed(int n) => n < 0 ? '−${-n}' : '$n';
}
