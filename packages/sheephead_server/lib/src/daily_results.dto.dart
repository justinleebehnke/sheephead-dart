/// One finished hand of the daily match: the player's points beside what
/// the day's analysis found: the best line, the AI's and a novice's.
class DailyHandResultDto {
  const DailyHandResultDto({
    required this.points,
    required this.best,
    required this.ai,
    required this.novice,
    required this.seed,
    required this.seat,
    this.moments = const [],
  });
  final int points;
  final int best;
  final int ai;
  final double novice;

  /// The hand's deal and the player's seat: told once the hand is played,
  /// so the player can practise it again.
  final int seed;
  final int seat;

  /// The choices that cost the player most, in hindsight, as the wire
  /// tells them.
  final List<Map<String, Object?>> moments;
}

/// A player's results today. [place] of [of] once they have finished the
/// day: their total's place among everyone who has (equal totals share).
class DailyResultsDto {
  const DailyResultsDto({
    required this.hands,
    this.place,
    this.of,
    this.streak = 0,
  });
  final List<DailyHandResultDto> hands;
  final int? place;
  final int? of;

  /// Days in a row the player has finished the whole match, alive through
  /// today until today is over.
  final int streak;
}

/// One row of today's leaderboard. [email] stays on the server: the route
/// shows the player's chosen name instead.
class LeaderboardRowDto {
  const LeaderboardRowDto({
    required this.place,
    required this.email,
    required this.total,
    required this.hands,
    required this.isMe,
  });
  final int place;
  final String email;
  final int total;

  /// The points of each hand, in order.
  final List<int> hands;

  /// Whether this row is the player who asked.
  final bool isMe;
}

/// One daily match the player finished: their total, the AI's on the same
/// hands from the same seats, and the difference.
class DailyHistoryDayDto {
  const DailyHistoryDayDto({
    required this.date,
    required this.points,
    required this.ai,
    required this.vsAi,
  });
  final String date;
  final int points;
  final int ai;
  final int vsAi;
}

/// Every daily match the player finished, newest first.
class DailyHistoryDto {
  const DailyHistoryDto({
    required this.days,
    this.daysPlayed = 0,
    this.avgVsAi = 0,
    this.streak = 0,
    this.bestStreak = 0,
  });
  final List<DailyHistoryDayDto> days;
  final int daysPlayed;

  /// The player's points less the AI's, on average a day; 0 with no days.
  final double avgVsAi;
  final int streak;
  final int bestStreak;
}

/// Which days the standings count.
enum StandingsPeriod { week, allTime }

/// One player's place in the standings. [email] stays on the server: the
/// route shows the player's chosen name instead.
class StandingRowDto {
  const StandingRowDto({
    required this.place,
    required this.email,
    required this.days,
    required this.avgVsAi,
    required this.isMe,
  });
  final int place;
  final String email;

  /// Days finished in the period.
  final int days;

  /// Points less the AI's, on average a day.
  final double avgVsAi;
  final bool isMe;
}
