import 'package:sheephead_engine/sheephead_engine.dart';

/// Today's daily match as the server tells it before play: its date and
/// how many hands.
class DailyMatchDto {
  const DailyMatchDto({required this.date, required this.hands});
  final String date;
  final int hands;
}

/// A seat at the table for one hand of the daily match.
class DailyTicketDto {
  const DailyTicketDto({
    required this.code,
    required this.token,
    required this.seat,
    required this.hand,
  });
  final String code;
  final String token;
  final int seat;

  /// Which hand of the day, from 1.
  final int hand;
}

/// One finished hand: the player's points beside what the day's analysis
/// found: the best line, the AI's and a novice's.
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

  /// The hand's deal and the player's seat, to practise it again.
  final int seed;
  final int seat;

  /// The choices that cost the player most, in hindsight.
  final List<DailyMomentDto> moments;
}

/// A choice that cost the player: in hindsight, doing what the AI did
/// there, and nothing else differently, would have scored [inHindsight]
/// instead of [points]. [summary] and [reasons] are why the AI chose as it did.
class DailyMomentDto {
  const DailyMomentDto({
    required this.played,
    required this.aiChoice,
    required this.points,
    required this.inHindsight,
    required this.summary,
    required this.reasons,
    this.trick = 0,
    this.table = const [],
  });
  final CommandDto played;
  final CommandDto aiChoice;
  final int points;
  final int inHindsight;
  final String summary;
  final List<String> reasons;

  /// The trick of a card choice, from 1; 0 when it is not a card.
  final int trick;

  /// The cards already on the table when it was made.
  final List<Card> table;
}

/// The player's results today; [place] of [of] once they have finished.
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

  /// Days in a row the player has finished the whole match.
  final int streak;
}

/// One row of today's leaderboard: a player by the name they chose, their
/// total and each hand's points; [isMe] for the player looking.
class LeaderboardRowDto {
  const LeaderboardRowDto({
    required this.place,
    required this.name,
    required this.total,
    required this.hands,
    required this.isMe,
  });
  final int place;
  final String name;
  final int total;
  final List<int> hands;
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
    required this.daysPlayed,
    required this.avgVsAi,
    required this.streak,
    required this.bestStreak,
  });
  final List<DailyHistoryDayDto> days;
  final int daysPlayed;

  /// The player's points less the AI's, on average a day.
  final double avgVsAi;
  final int streak;
  final int bestStreak;
}

/// One player's place in the standings, by average points against the AI.
class StandingRowDto {
  const StandingRowDto({
    required this.place,
    required this.name,
    required this.days,
    required this.avgVsAi,
    required this.isMe,
  });
  final int place;
  final String name;

  /// Days finished in the period.
  final int days;
  final double avgVsAi;
  final bool isMe;
}
