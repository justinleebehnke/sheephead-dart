import 'daily_results.dto.dart';

/// What a player gets on asking to play today's match.
sealed class DailyPlayResult {
  const DailyPlayResult();
}

/// Seated at the table for their next hand.
final class DailySeat extends DailyPlayResult {
  const DailySeat({
    required this.code,
    required this.token,
    required this.seat,
    required this.hand,
  });
  final String code;
  final String token;
  final int seat;

  /// Which of the day's hands this is, from 1.
  final int hand;
}

final class NoMatchToday extends DailyPlayResult {
  const NoMatchToday();
}

/// Every hand of today's match is played.
final class DayDone extends DailyPlayResult {
  const DayDone();
}

/// The server holds as many tables as it is allowed.
final class TablesFull extends DailyPlayResult {
  const TablesFull();
}

/// Seats each player at their own tables for today's match.
abstract interface class IDailyTables {
  /// Seats the player at their next hand, or back at the one they left.
  DailyPlayResult play(String email);

  /// The player's results today: each hand they have finished, and their
  /// place once they have finished the day.
  DailyResultsDto results(String email);

  /// Every match [email] has finished, newest first, against the AI.
  DailyHistoryDto history(String email);

  /// Everyone who finished enough days in [period], best average against
  /// the AI first: the top ten, and [email] with their neighbours.
  List<StandingRowDto> standings(String email, StandingsPeriod period);

  /// Today's leaderboard for [email]: everyone who finished, best total
  /// first, the top ten and the player with their neighbours. Null until
  /// the player has finished the day.
  List<LeaderboardRowDto>? leaderboard(String email);
}
