import '../../command.dto.dart';
import '../../game_config.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import '../hand_evaluator.interface.dart';

/// Adjusts a pick decision for what replaying thousands of deals showed:
/// - late seats should pick lighter: the third seat and the dealer pick any
///   hand of strength [latePickStrength] or more;
/// - holding the J♦ means going alone, which needs about two more trump:
///   pick it only from strength [partnerCardStrength], or
///   [dealerPartnerCardStrength] for the dealer, who sees every pass first.
class SeatPickAdjuster implements IAdvisor {
  const SeatPickAdjuster(
    this._inner,
    this._hands,
    this._config, {
    this.latePickStrength = 8,
    this.partnerCardStrength = 11,
    this.dealerPartnerCardStrength = 9,
  });

  final IAdvisor _inner;
  final IHandEvaluator _hands;
  final GameConfig _config;
  final int latePickStrength;
  final int partnerCardStrength;
  final int dealerPartnerCardStrength;

  static const _scale =
      'Hand strength counts 3 for each of the top five trump, 2 for the next '
      'four, and 1 for any other trump or fail ace.';

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final advice = _inner.advise(view);
    if (advice == null) return null;
    final passes = view.opponents.where((o) => o.isPassed).length;
    final isDealer = passes == _config.playerCount - 1;
    final isThird = passes == _config.playerCount - 2;
    final strength = _hands.strength(view.hand);

    var result = advice;
    if (advice.command is PassCommandDto &&
        (isDealer || isThird) &&
        strength >= latePickStrength) {
      result = AdviceDto(
        command: PickCommandDto(view.id),
        summary: 'Pick',
        reasons: [
          isDealer
              ? 'You deal and everyone passed: you see the most and play '
                    'last to the first trick, and the passes say the blind '
                    'likely holds trump.'
              : 'Only the dealer is left behind you: late seats know more '
                    'and can pick lighter.',
          'Your hand strength of $strength is enough from this seat '
              '($latePickStrength or more). $_scale',
        ],
      );
    }

    final holdsPartnerCard = view.hand.contains(_config.partnerCard);
    final need = isDealer ? dealerPartnerCardStrength : partnerCardStrength;
    if (result.command is PickCommandDto &&
        holdsPartnerCard &&
        strength < need) {
      return AdviceDto(
        command: PassCommandDto(view.id),
        summary: 'Pass',
        reasons: [
          'You hold the J♦, so if you pick you have no partner: you go '
              'alone, and a lone hand needs about two more trump than a '
              'shared one.',
          'Your hand strength of $strength is short of the $need that takes'
              '${isDealer ? ' even for the dealer' : ''}. $_scale',
        ],
      );
    }
    if (result.command is PickCommandDto && holdsPartnerCard) {
      return AdviceDto(
        command: result.command,
        summary: result.summary,
        reasons: [
          ...result.reasons,
          'You hold the J♦, so you will play alone; your strength of '
              '$strength is enough for that.',
        ],
      );
    }
    return result;
  }
}
