import '../command.dto.dart';
import '../player_view.dto.dart';
import 'advice.dto.dart';
import 'advisor.interface.dart';
import 'principles/pick_counter.interface.dart';

/// Steal only with a hand that counts [IPickCounter.stealNeed] or more on
/// the count toward stealing, by the seat that picked: stealing means playing
/// alone without seeing the blind.
class StealAdvisor implements IAdvisor {
  const StealAdvisor(this._counter);

  final IPickCounter _counter;

  static const _seatNames = ['First', 'Second', 'Third'];

  @override
  AdviceDto advise(PlayerViewDto view) {
    final count = view.hand.fold(0, (s, c) => s + _counter.stealValue(c));
    // Everyone before the picker passed, and nobody after them had a turn.
    final pickerSeat = view.opponents.where((o) => o.isPassed).length;
    final threshold = _counter.stealNeed(pickerSeat);
    final steals = count >= threshold;
    return AdviceDto(
      command: steals
          ? StealCommandDto(view.id)
          : DeclineStealCommandDto(view.id),
      summary: steals ? 'Steal the blind' : 'Decline the steal',
      reasons: [
        'Your count is $count. ${_seatNames[pickerSeat]} seat picked, so '
            'steal at $threshold or more: stealing means playing alone '
            'without seeing the blind.',
        _counter.stealScale(),
      ],
    );
  }
}
