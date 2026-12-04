/// One hand of a daily match: dealt from [seed], played from [seat], with
/// what was possible there, chosen on the maintainer's machine.
class DailyHandDto {
  const DailyHandDto({
    required this.seed,
    required this.seat,
    required this.best,
    required this.ai,
    required this.novice,
  });

  final int seed;

  /// The seat the player plays, counted from the dealer of the first deal.
  final int seat;

  /// The best score any of the players the hand was tried with reached:
  /// the AIs and the novices.
  final int best;

  /// The AI's score in the player's seat.
  final int ai;

  /// A novice's average score in the player's seat.
  final double novice;
}

/// A day of the daily match: the same hands for everyone.
class DailyDayDto {
  const DailyDayDto({
    required this.date,
    required this.aiVersion,
    required this.hands,
  });

  /// The day it is played, as `YYYY-MM-DD`.
  final String date;

  /// The AI the day was chosen against, e.g. `v9`: its scores hold only for
  /// that AI.
  final String aiVersion;
  final List<DailyHandDto> hands;
}
