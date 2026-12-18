import 'daily_match.dto.dart';

/// The server's daily match.
abstract interface class IDailyMatch {
  /// Today's match, or null if there is none or the server can't be asked.
  Future<DailyMatchDto?> today();

  /// A seat at the player's next hand, or back at the one they left; null
  /// if the server refuses (not signed in, nothing left to play).
  Future<DailyTicketDto?> play(String session);

  /// The player's results today, or null if the server refuses or can't
  /// be asked.
  Future<DailyResultsDto?> results(String session);

  /// Every day the player finished, newest first, against the AI; null if
  /// the server refuses or can't be asked.
  Future<DailyHistoryDto?> history(String session);

  /// The standings by average points against the AI, this week's or
  /// [allTime]; null if the server refuses or can't be asked.
  Future<List<StandingRowDto>?> standings(
    String session, {
    required bool allTime,
  });

  /// Today's leaderboard, or null until the player has finished the day
  /// (or if the server can't be asked).
  Future<List<LeaderboardRowDto>?> leaderboard(String session);
}
