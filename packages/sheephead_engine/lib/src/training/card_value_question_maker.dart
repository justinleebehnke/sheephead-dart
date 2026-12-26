import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// "What does this card count?": the AI's pick count, one card at a time.
/// Every fourth question is the J♦, which is left out of the count and
/// raises the number needed instead, so it asks for that, in a seat.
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
    for (var i = 0; i < count; i++) i % 4 == 3 ? _askPartnerCard() : _askCard(),
  ];

  ChoiceQuestion _askCard() {
    final cards = [
      for (final c in _deck)
        if (c != _partnerCard) c,
    ];
    final card = _shuffler.shuffle(cards).first;
    final value = _counter.value(card);
    return _question(
      label: 'Your card',
      card: card,
      prompt: 'What does this card count toward picking?',
      right: value,
      others: {for (final c in cards) _counter.value(c)},
      why: '${_counter.workings([card])} = $value.',
    );
  }

  ChoiceQuestion _askPartnerCard() {
    final seat = _shuffler.shuffle([0, 1, 2, 3]).first;
    final needs = [
      for (var s = 0; s < _seatNames.length; s++)
        _counter.need(s, [_partnerCard]),
    ];
    return _question(
      label: 'You are ${_seatNames[seat]}',
      card: _partnerCard,
      prompt:
          'You hold the ${_partnerCard.label}. What must your other five '
          'count to pick?',
      right: needs[seat],
      others: {
        ...needs,
        for (var s = 0; s < _seatNames.length; s++) _counter.need(s, const []),
      },
      why:
          'Leave the ${_partnerCard.label} out. Pick with it and you play '
          'alone; pass, and someone after you may pick and be your partner. '
          'So you need ${needs[0]} first, ${needs[1]} second, ${needs[2]} '
          'third, but only ${needs[3]} as the dealer, with nobody after you.',
    );
  }

  ChoiceQuestion _question({
    required String label,
    required Card card,
    required String prompt,
    required int right,
    required Set<int> others,
    required String why,
  }) {
    final wrong = _shuffler.shuffle([
      for (final o in others)
        if (o != right) o,
    ]);
    final options = _shuffler.shuffle([right, ...wrong.take(3)]);
    return (
      rows: [
        (label: label, cards: [card]),
      ],
      prompt: prompt,
      options: [for (final o in options) '$o'],
      answers: {options.indexOf(right)},
      why: why,
    );
  }
}
