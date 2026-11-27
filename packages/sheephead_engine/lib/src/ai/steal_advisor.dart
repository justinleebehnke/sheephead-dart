import '../command.dto.dart';
import '../player_view.dto.dart';
import 'advice.dto.dart';
import 'advisor.interface.dart';
import 'hand_evaluator.interface.dart';

/// Steal only with a hand strong enough to beat all three opponents alone,
/// without ever seeing the blind.
class StealAdvisor implements IAdvisor {
  const StealAdvisor(this._hands, {required int threshold})
    : _threshold = threshold;

  final IHandEvaluator _hands;
  final int _threshold;

  @override
  AdviceDto advise(PlayerViewDto view) {
    final strength = _hands.strength(view.hand);
    if (strength >= _threshold) {
      return AdviceDto(
        command: StealCommandDto(view.id),
        summary: 'Steal the blind',
        reasons: [
          'Your hand has a strength of $strength; $_threshold or more can '
              'win alone against the whole table.',
        ],
      );
    }
    return AdviceDto(
      command: DeclineStealCommandDto(view.id),
      summary: 'Decline the steal',
      reasons: [
        'Stealing means playing alone without seeing the blind; a strength '
            'of $strength is short of the $_threshold that takes.',
      ],
    );
  }
}
