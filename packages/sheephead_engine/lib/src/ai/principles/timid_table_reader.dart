import '../../player_view.dto.dart';
import 'pick_counter.interface.dart';
import 'timid_table_reader.interface.dart';

/// Two signs make a timid table (v21): a passed-out hand is one, and so is a
/// hand another player passed that counted [_margin] or more over what their
/// seat needs. One sign is not enough: a single timid player would set it
/// off, which lost points; see `AI_PRINCIPLES.md`.
class TimidTableReader implements ITimidTableReader {
  const TimidTableReader(this._counter);

  final IPickCounter _counter;

  static const _signs = 2;
  static const _margin = 3;

  @override
  bool isTimid(PlayerViewDto view) {
    var signs = view.passOuts;
    for (final passed in view.passedHands) {
      if (passed.playerId == view.id) continue;
      final count = passed.cards.fold(0, (s, c) => s + _counter.value(c));
      if (count >= _counter.need(passed.seat, passed.cards) + _margin) signs++;
    }
    return signs >= _signs;
  }
}
