import '../../command.dto.dart';
import '../../game_config.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'blind_estimator.interface.dart';
import 'pick_patterns.interface.dart';

/// Picks the way the strategy guide does, weighing the seat:
/// - a strong hand is picked from any seat;
/// - a light hand is picked first in line only if it can bleed trump from
///   the opening lead;
/// - the middle seats have neither the lead nor the information, so they
///   pick strong hands only;
/// - the dealer, last in line, reads the passes: everyone passing makes the
///   blind likelier to hold trump, and the dealer plays last to the first
///   trick with the most to go on.
class GuidePickAdvisor implements IAdvisor {
  const GuidePickAdvisor(
    this._patterns,
    this._blind,
    this._config, {
    this.dealerTwoTrumpChance = 0.5,
    this.maxPartnerCardRisk = 0.15,
  });

  final IPickPatterns _patterns;
  final IBlindEstimator _blind;
  final GameConfig _config;

  /// How likely two trump in the blind must be for the dealer to pick light.
  final double dealerTwoTrumpChance;

  /// The most risk of the J♦ in the blind (forcing a light picker alone)
  /// worth taking.
  final double maxPartnerCardRisk;

  @override
  AdviceDto advise(PlayerViewDto view) {
    final passes = view.opponents.where((o) => o.isPassed).length;
    final isFirst = passes == 0;
    final isLast = passes == _config.playerCount - 1;
    final pattern = _patterns.match(view.hand);

    if (pattern == null) {
      return _pass(view, 'Your hand is not one worth picking on.');
    }
    final holding = 'You hold ${pattern.description}.';
    if (pattern.isStrong) {
      return _pick(view, [holding, 'That is worth picking from any seat.']);
    }
    if (isFirst) {
      return _patterns.canBleedTrump(view.hand)
          ? _pick(view, [
              holding,
              'You are first in line and lead the first trick: you can '
                  'lead trump straight away and keep leading it.',
            ])
          : _pass(
              view,
              '$holding First in line you know nothing about the '
              'others, and this hand cannot keep leading trump.',
            );
    }
    if (!isLast) {
      return _pass(
        view,
        '$holding In a middle seat you have neither the '
        'lead nor the information to pick light.',
      );
    }

    final blind = _blind.estimate(view);
    final twoTrump = _percent(blind.chanceOfTwoTrump);
    final partner = _percent(blind.partnerCardChance);
    if (blind.partnerCardChance > maxPartnerCardRisk) {
      return _pass(
        view,
        '$holding The J♦ is in the blind $partner of the '
        'time, which would leave you alone on a light hand.',
      );
    }
    if (blind.chanceOfTwoTrump < dealerTwoTrumpChance) {
      return _pass(
        view,
        '$holding Even after the passes the blind holds two '
        'trump only $twoTrump of the time.',
      );
    }
    return _pick(view, [
      holding,
      'You deal and everyone passed, so the trump is spread thin: the blind '
          'holds two trump $twoTrump of the time, and the J♦ is in it only '
          '$partner of the time.',
      'You also play last to the first trick, seeing every card first.',
    ]);
  }

  String _percent(double chance) => '${(chance * 100).round()}%';

  AdviceDto _pick(PlayerViewDto view, List<String> reasons) => AdviceDto(
    command: PickCommandDto(view.id),
    summary: 'Pick',
    reasons: reasons,
  );

  AdviceDto _pass(PlayerViewDto view, String reason) => AdviceDto(
    command: PassCommandDto(view.id),
    summary: 'Pass',
    reasons: [reason],
  );
}
