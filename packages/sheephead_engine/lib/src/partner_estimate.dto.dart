import 'player_id.dart';

/// How likely the viewer should think another player is the picker's hidden
/// partner, and the public evidence behind it.
class PartnerEstimateDto {
  const PartnerEstimateDto({
    required this.playerId,
    required this.percent,
    required this.evidence,
  });

  final PlayerId playerId;

  /// 0 to 100. The estimates for one view add up to 100 while the partner
  /// is unknown; 100 for a revealed partner.
  final int percent;

  /// One sentence per thing that moved the estimate, oldest first.
  final List<String> evidence;
}
