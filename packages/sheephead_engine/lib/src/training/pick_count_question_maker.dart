import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// Pick or pass by the count: a hand and a seat, half picks and half
/// passes. The line is our AI's, from our research, and said so.
class PickCountQuestionMaker implements IChoiceQuestionMaker {
  const PickCountQuestionMaker(this._deck, this._counter, this._shuffler);

  final List<Card> _deck;
  final IPickCounter _counter;
  final IShuffler _shuffler;

  static const _maxDeals = 50000;
  static const _seatNames = [
    'first to choose',
    'second to choose',
    'third to choose',
    'the dealer',
  ];

  @override
  List<ChoiceQuestion> make(int count) {
    var picks = (count + 1) ~/ 2;
    var passes = count ~/ 2;
    final questions = <ChoiceQuestion>[];
    for (var deal = 0; deal < _maxDeals && picks + passes > 0; deal++) {
      final hand = _shuffler.shuffle(_deck).sublist(0, 6);
      final seat = deal % _seatNames.length;
      final values = [for (final c in hand) _counter.value(c, seat)];
      final total = values.fold(0, (s, v) => s + v);
      final isPick = total >= _counter.need(seat);
      if (isPick ? picks == 0 : passes == 0) continue;
      isPick ? picks-- : passes--;
      questions.add(_question(hand, seat, values, total, isPick));
    }
    return _shuffler.shuffle(questions);
  }

  ChoiceQuestion _question(
    List<Card> hand,
    int seat,
    List<int> values,
    int total,
    bool isPick,
  ) {
    final need = _counter.need(seat);
    final parts = [
      for (var i = 0; i < hand.length; i++)
        '${hand[i].label} ${values[i] < 0 ? '−${-values[i]}' : values[i]}',
    ];
    return (
      rows: [(label: 'You are ${_seatNames[seat]}', cards: hand)],
      prompt: 'Count it: pick or pass?',
      options: const ['Pick', 'Pass'],
      answers: {isPick ? 0 : 1},
      why:
          '${parts.join(' · ')} = $total. ${_seatNames[seat][0].toUpperCase()}'
          '${_seatNames[seat].substring(1)} picks at $need, our AI\'s line '
          'from our research: '
          '${isPick ? '${total - need} to spare.' : '${need - total} short.'}',
    );
  }
}
