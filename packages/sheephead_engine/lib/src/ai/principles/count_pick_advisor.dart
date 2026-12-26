import '../../card.dart';
import '../../command.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'pick_counter.interface.dart';

/// Picks by a count anyone can do at the table (v10; see [IPickCounter]):
/// pick when the hand's count reaches the seat's number.
class CountPickAdvisor implements IAdvisor {
  const CountPickAdvisor(this._counter, this._partnerCard);

  final IPickCounter _counter;
  final Card _partnerCard;

  static const _seatNames = ['first', 'second', 'third'];
  static const _lastSeat = 3;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final passes = view.opponents.where((o) => o.isPassed).length;
    final seat = passes.clamp(0, _lastSeat);
    final count = view.hand.fold(0, (sum, c) => sum + _counter.value(c));
    final need = _counter.need(seat, view.hand);
    final isAlone = view.hand.contains(_partnerCard);
    final isPick = count >= need;
    final where = seat == _lastSeat
        ? 'As the last to choose'
        : 'In ${_seatNames[seat]} seat';
    return AdviceDto(
      command: isPick ? PickCommandDto(view.id) : PassCommandDto(view.id),
      summary: isPick ? 'Pick' : 'Pass',
      reasons: [
        'Your count is $count: ${_counter.workings(view.hand)}.',
        '$where you pick at $need${isPick ? ' or more' : ''}'
            '${isAlone ? ' holding the ${_partnerCard.label}, since you would '
                      'play alone' : ''}'
            '${isPick ? '.' : ': you are ${need - count} short.'}',
        _counter.scale(),
      ],
    );
  }
}
