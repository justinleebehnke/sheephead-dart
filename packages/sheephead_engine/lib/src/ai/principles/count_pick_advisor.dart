import '../../command.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'pick_counter.interface.dart';

/// Picks by a count anyone can do at the table (v10; see [IPickCounter]):
/// pick when the hand's count reaches the seat's number.
class CountPickAdvisor implements IAdvisor {
  const CountPickAdvisor(this._counter);

  final IPickCounter _counter;

  static const _seatNames = ['first', 'second', 'third'];
  static const _lastSeat = 3;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final passes = view.opponents.where((o) => o.isPassed).length;
    final seat = passes.clamp(0, _lastSeat);
    final values = [
      for (final card in view.hand) (card, _counter.value(card, seat)),
    ];
    final count = values.fold(0, (sum, v) => sum + v.$2);
    final need = _counter.need(seat);
    final isPick = count >= need;
    final where = seat == _lastSeat
        ? 'As the last to choose'
        : 'In ${_seatNames[seat]} seat';
    return AdviceDto(
      command: isPick ? PickCommandDto(view.id) : PassCommandDto(view.id),
      summary: isPick ? 'Pick' : 'Pass',
      reasons: [
        'Your count is $count: '
            '${values.map((v) => '${v.$1.label} ${_signed(v.$2)}').join(', ')}.',
        isPick
            ? '$where you pick at $need or more.'
            : '$where you pick at $need: you are ${need - count} short.',
        _counter.scale(),
      ],
    );
  }

  static String _signed(int n) => n < 0 ? '−${-n}' : '$n';
}
