import 'daily_match.dto.dart';

/// What a player shares about their day: how it went, never the cards.
abstract interface class IShareText {
  String forDay(DailyMatchDto match, DailyResultsDto results);

  /// A square per hand for anyone's [points], beside the AI and the novice
  /// in [day]'s hands.
  String squares(List<int> points, List<DailyHandResultDto> day);
}
