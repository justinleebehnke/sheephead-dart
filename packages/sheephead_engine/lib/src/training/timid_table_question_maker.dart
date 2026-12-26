import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// Bold or timid table: pick or pass when the question says how the others
/// pick. Three in five are hands the kind of table decides (a pick at a
/// bold one, a pass at a timid one); the rest go the same way at both, so
/// the table's name never gives the answer away.
class TimidTableQuestionMaker implements IChoiceQuestionMaker {
  const TimidTableQuestionMaker(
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

  /// How far from the line a hand both tables agree on may be.
  static const _near = 6;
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
      ?_ask(isTimid: i.isEven, isDecidedByTable: i % 5 < 3),
  ]);

  ChoiceQuestion? _ask({
    required bool isTimid,
    required bool isDecidedByTable,
  }) {
    for (var deal = 0; deal < _maxDeals; deal++) {
      final hand = _sorter.sort(_shuffler.shuffle(_deck).sublist(0, 6));
      final seat = _shuffler.shuffle([0, 1, 2, 3]).first;
      final total = hand.fold(0, (s, c) => s + _counter.value(c));
      final bold = _counter.need(seat, hand);
      final timid = _counter.timidNeed(seat, hand);
      if ((total >= bold && total < timid) != isDecidedByTable) continue;
      final need = isTimid ? timid : bold;
      final isPick = total >= need;
      if (!isDecidedByTable &&
          (isPick != isTimid || (total - need).abs() > _near)) {
        continue;
      }
      return _question(hand, seat, total, need, isTimid: isTimid);
    }
    return null;
  }

  ChoiceQuestion _question(
    List<Card> hand,
    int seat,
    int total,
    int need, {
    required bool isTimid,
  }) {
    final isPick = total >= need;
    final table = isTimid ? 'timid' : 'bold';
    final jack = hand.contains(_partnerCard)
        ? ' holding the ${_partnerCard.label}'
        : '';
    return (
      rows: [
        (
          label:
              '${isTimid ? 'Timid' : 'Bold'} table: you are '
              '${_seatNames[seat]}',
          cards: hand,
        ),
      ],
      prompt: 'Count it: pick or pass?',
      options: const ['Pick', 'Pass'],
      answers: {isPick ? 0 : 1},
      why:
          'Your count: ${_counter.workings(hand)} = $total. At a $table '
          'table ${_seatNames[seat]} picks at $need$jack, from our research: '
          '${isPick ? '${total - need} to spare.' : '${need - total} short.'}'
          '${isTimid && need != _counter.need(seat, hand) ? ' Timid players may pass good hands, so their '
                    'passes tell you less.' : ''}',
    );
  }
}
