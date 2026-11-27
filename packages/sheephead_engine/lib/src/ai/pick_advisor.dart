import '../command.dto.dart';
import '../player_view.dto.dart';
import 'advice.dto.dart';
import 'advisor.interface.dart';
import 'hand_evaluator.interface.dart';

/// Pick when the hand is strong enough to carry the blind.
class PickAdvisor implements IAdvisor {
  const PickAdvisor(this._hands, {required int threshold})
    : _threshold = threshold;

  final IHandEvaluator _hands;
  final int _threshold;

  @override
  AdviceDto advise(PlayerViewDto view) {
    final strength = _hands.strength(view.hand);
    if (strength >= _threshold) {
      return AdviceDto(
        command: PickCommandDto(view.id),
        summary: 'Pick',
        reasons: [
          'Your hand has a strength of $strength; $_threshold or more is '
              'enough to pick on.',
        ],
      );
    }
    return AdviceDto(
      command: PassCommandDto(view.id),
      summary: 'Pass',
      reasons: [
        'Your hand has a strength of $strength; you want at least '
            '$_threshold to pick.',
      ],
    );
  }
}
