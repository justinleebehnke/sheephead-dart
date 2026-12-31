import '../../card.dart';
import '../../command.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'pick_counter.interface.dart';
import 'timid_table_reader.interface.dart';

/// Picks by a count anyone can do at the table (v10; see [IPickCounter]):
/// pick when the hand's count reaches the seat's number, a higher one once
/// the table has shown it is timid (v21).
class CountPickAdvisor implements IAdvisor {
  const CountPickAdvisor(this._counter, this._partnerCard, this._table);

  final IPickCounter _counter;
  final Card _partnerCard;
  final ITimidTableReader _table;

  static const _seatNames = ['first', 'second', 'third'];
  static const _lastSeat = 3;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final passes = view.opponents.where((o) => o.isPassed).length;
    final seat = passes.clamp(0, _lastSeat);
    final count = view.hand.fold(0, (sum, c) => sum + _counter.value(c));
    final usual = _counter.need(seat, view.hand);
    final need = _table.isTimid(view)
        ? _counter.timidNeed(seat, view.hand)
        : usual;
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
        if (need == usual)
          _counter.scale()
        else
          'This table is timid: it has passed out hands or passed good ones. '
              "Their passes don't mean weak cards, so you need more than the "
              'usual $usual.',
      ],
    );
  }
}
