import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Picker on lead holding the boss trump, with few trump left out: cash it.
class PickerCashesBoss implements IPlayPrinciple {
  const PickerCashesBoss(this._values, {this.maxOutstanding = 8});

  final ICardValues _values;

  /// Cash the boss once this many trump or fewer are still out.
  final int maxOutstanding;

  @override
  AdviceDto? advise(TableReadDto read) {
    final boss = read.bossTrump;
    if (read.role != PlayRole.picker || read.trick.isNotEmpty) return null;
    if (boss == null || read.outstandingTrump.length > maxOutstanding) {
      return null;
    }
    final out = read.outstandingTrump.length;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: boss),
      summary: 'Lead the ${boss.label}',
      reasons: [
        'Your ${boss.label} is the highest trump left: nobody can beat it.',
        'Only $out trump ${out == 1 ? 'is' : 'are'} still out, so cash it '
            'now: it takes the trick and pulls ${out == 0 ? 'nothing' : 'more trump'} '
            'from the defenders, and you keep the lead.',
        if (_values.points(boss) > 0)
          'It also brings its own ${_values.points(boss)} points home.',
      ],
    );
  }
}
