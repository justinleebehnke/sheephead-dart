import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../shuffler.interface.dart';
import 'pick_question.dart';
import 'pick_question_maker.interface.dart';

/// Deals two hands at a time and keeps those that rank honestly for the
/// level: no ties, and far enough apart that the order is not a coin toss
/// (or, for advanced, close to the line on purpose).
class PickQuestionMaker implements IPickQuestionMaker {
  const PickQuestionMaker(this._deck, this._counter, this._shuffler);

  final List<Card> _deck;
  final IPickCounter _counter;
  final IShuffler _shuffler;

  static const _handSize = 6;
  static const _hands = 2;
  static const _seats = 4;
  static const _maxDeals = 200000;

  /// The least gap between neighbours in the ranking, by level.
  static const _basicGap = 4;
  static const _intermediateGap = 3;

  /// How near the line an advanced hand is.
  static const _close = 3;

  @override
  List<PickQuestion> make(PickLevel level, int count) {
    final questions = <PickQuestion>[];
    for (var deal = 0; deal < _maxDeals && questions.length < count; deal++) {
      final dealt = _shuffler.shuffle(_deck);
      final hands = [
        for (var h = 0; h < _hands; h++)
          dealt.sublist(h * _handSize, (h + 1) * _handSize),
      ];
      final seats = _seatsFor(level, deal);
      final question = _question(level, hands, seats);
      if (question != null) questions.add(question);
    }
    return questions;
  }

  /// One seat for both hands, or (intermediate) two different seats.
  List<int> _seatsFor(PickLevel level, int deal) {
    if (level != PickLevel.intermediate) {
      return List.filled(_hands, deal % _seats);
    }
    return _shuffler.shuffle([0, 1, 2, 3]).sublist(0, _hands);
  }

  int _margin(List<Card> hand, int seat) =>
      _count(hand, seat) - _counter.need(seat);

  int _count(List<Card> hand, int seat) =>
      hand.fold(0, (sum, c) => sum + _counter.value(c, seat));

  /// Indices of [margins], highest first; null on a tie closer than [gap].
  List<int>? _rank(List<int> margins, int gap) {
    final order = [for (var i = 0; i < margins.length; i++) i]
      ..sort((a, b) => margins[b].compareTo(margins[a]));
    for (var i = 1; i < order.length; i++) {
      if (margins[order[i - 1]] - margins[order[i]] < gap) return null;
    }
    return order;
  }

  PickQuestion? _question(
    PickLevel level,
    List<List<Card>> hands,
    List<int> seats,
  ) {
    final margins = [
      for (var h = 0; h < _hands; h++) _margin(hands[h], seats[h]),
    ];
    final order = switch (level) {
      PickLevel.basic => _sameFromEverySeat(hands),
      PickLevel.intermediate => _seatMatters(hands, margins),
      PickLevel.advanced =>
        margins.every((m) => m.abs() <= _close) ? _rank(margins, 1) : null,
    };
    if (order == null) return null;
    return (
      hands: [for (var h = 0; h < _hands; h++) _hand(hands[h], seats[h])],
      isSeatShown: level != PickLevel.basic,
      safestFirst: order,
      scale: _counter.scale(),
    );
  }

  /// The basic order: far apart and the same whichever seat they sit in.
  List<int>? _sameFromEverySeat(List<List<Card>> hands) {
    List<int>? first;
    for (var seat = 0; seat < _seats; seat++) {
      final order = _rank([for (final h in hands) _margin(h, seat)], _basicGap);
      if (order == null) return null;
      first ??= order;
      if (order.join() != first.join()) return null;
    }
    return first;
  }

  /// The intermediate order: clear in the seats shown, and not the order
  /// the bare counts would give, so the seat is what decides it.
  List<int>? _seatMatters(List<List<Card>> hands, List<int> margins) {
    final order = _rank(margins, _intermediateGap);
    if (order == null) return null;
    final bare = _rank([for (final h in hands) _count(h, 0)], 1);
    return bare == null || bare.join() == order.join() ? null : order;
  }

  PickHand _hand(List<Card> hand, int seat) {
    final values = [for (final c in hand) _counter.value(c, seat)];
    return (
      hand: hand,
      seat: seat,
      count: values.fold(0, (sum, v) => sum + v),
      need: _counter.need(seat),
      values: values,
    );
  }
}
