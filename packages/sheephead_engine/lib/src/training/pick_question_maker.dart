import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../shuffler.interface.dart';
import 'pick_question.dart';
import 'pick_question_maker.interface.dart';

/// Deals random hands and keeps those whose distance from the pick line
/// fits the level: well clear of it for basic and intermediate, close to
/// it for advanced.
class PickQuestionMaker implements IPickQuestionMaker {
  const PickQuestionMaker(this._deck, this._counter, this._shuffler);

  final List<Card> _deck;
  final IPickCounter _counter;
  final IShuffler _shuffler;

  static const _handSize = 6;
  static const _seats = 4;
  static const _maxDeals = 50000;

  /// How far past the line a clear pick is, and short of it a clear pass.
  static const _basicMargin = 4;
  static const _clearPick = 3;
  static const _clearPass = -4;
  static const _close = 2;

  @override
  List<PickQuestion> make(PickLevel level, int count) {
    var picks = (count + 1) ~/ 2;
    var passes = count ~/ 2;
    final questions = <PickQuestion>[];
    for (var deal = 0; deal < _maxDeals && picks + passes > 0; deal++) {
      final hand = _shuffler.shuffle(_deck).sublist(0, _handSize);
      final seat = deal % _seats;
      final margins = [for (var s = 0; s < _seats; s++) _margin(hand, s)];
      if (!_fits(level, margins, seat)) continue;
      final isPick = margins[seat] >= 0;
      if (isPick ? picks == 0 : passes == 0) continue;
      isPick ? picks-- : passes--;
      questions.add(_question(hand, seat, level, isPick));
    }
    return _shuffler.shuffle(questions);
  }

  int _margin(List<Card> hand, int seat) =>
      hand.fold(0, (sum, c) => sum + _counter.value(c, seat)) -
      _counter.need(seat);

  bool _fits(PickLevel level, List<int> margins, int seat) {
    final m = margins[seat];
    return switch (level) {
      PickLevel.basic =>
        margins.every((m) => m >= _basicMargin) ||
            margins.every((m) => m <= -_basicMargin),
      PickLevel.intermediate =>
        margins.any((m) => m >= 0) &&
            margins.any((m) => m < 0) &&
            (m >= _clearPick || m <= _clearPass),
      PickLevel.advanced => m >= -_close && m <= _close,
    };
  }

  PickQuestion _question(
    List<Card> hand,
    int seat,
    PickLevel level,
    bool isPick,
  ) {
    final values = [for (final c in hand) _counter.value(c, seat)];
    return (
      hand: hand,
      seat: seat,
      isSeatShown: level != PickLevel.basic,
      isPick: isPick,
      count: values.fold(0, (sum, v) => sum + v),
      need: _counter.need(seat),
      values: values,
      scale: _counter.scale(),
    );
  }
}
