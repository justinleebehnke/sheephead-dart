import '../command.dto.dart';
import '../player_view.dto.dart';
import 'advice.dto.dart';
import 'advisor.interface.dart';
import 'principles/pick_counter.interface.dart';

/// Steal only with a hand that counts [_threshold] or more on the pick
/// count (v11): stealing means playing alone without seeing the blind.
/// The threshold was fitted to steal offers played out both ways; see
/// `AI_PRINCIPLES.md`.
class StealAdvisor implements IAdvisor {
  const StealAdvisor(this._counter, {required int threshold})
    : _threshold = threshold;

  final IPickCounter _counter;
  final int _threshold;

  @override
  AdviceDto advise(PlayerViewDto view) {
    final count = view.hand.fold(0, (s, c) => s + _counter.value(c, 0));
    final steals = count >= _threshold;
    return AdviceDto(
      command: steals
          ? StealCommandDto(view.id)
          : DeclineStealCommandDto(view.id),
      summary: steals ? 'Steal the blind' : 'Decline the steal',
      reasons: [
        'Your count is $count; steal at $_threshold or more, since '
            'stealing means playing alone without seeing the blind.',
        _counter.scale(),
      ],
    );
  }
}
