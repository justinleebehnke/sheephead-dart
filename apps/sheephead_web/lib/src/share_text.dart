import 'daily_match.dto.dart';
import 'share_text.interface.dart';

/// The day in four lines: its date; a square per hand (⭐ beat the AI,
/// 🟩 matched it, 🟨 beat the novice, 🟥 not); the total, place and any
/// streak past a day; and where to play. No cards, so no spoilers.
class ShareText implements IShareText {
  const ShareText();

  @override
  String forDay(DailyMatchDto match, DailyResultsDto results) {
    final squares = this.squares([
      for (final hand in results.hands) hand.points,
    ], results.hands);
    final total = results.hands.fold(0, (a, h) => a + h.points);
    final summary = [
      _signed(total),
      if (results case DailyResultsDto(:final int place, :final int of))
        '${_ordinal(place)} of $of',
      if (results.streak > 1) '🔥${results.streak}',
    ].join(' · ');
    return [
      'Sheephead daily ${match.date}',
      squares,
      summary,
      'play.sheephead.club',
    ].join('\n');
  }

  @override
  String squares(List<int> points, List<DailyHandResultDto> day) => [
    for (final (i, p) in points.indexed)
      if (i >= day.length)
        ''
      else if (p > day[i].ai)
        '⭐'
      else if (p == day[i].ai)
        '🟩'
      else if (p > day[i].novice)
        '🟨'
      else
        '🟥',
  ].join();

  static String _signed(int n) => n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');

  static String _ordinal(int n) {
    final suffix = (n % 100 >= 11 && n % 100 <= 13)
        ? 'th'
        : switch (n % 10) {
            1 => 'st',
            2 => 'nd',
            3 => 'rd',
            _ => 'th',
          };
    return '$n$suffix';
  }
}
