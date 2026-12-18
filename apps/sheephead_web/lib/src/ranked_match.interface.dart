import 'daily_match.dto.dart';
import 'ranked_match.dto.dart';

/// The server's ranked matches.
abstract interface class IRankedMatch {
  /// A seat at the player's next hand (a ranked table is sat at like a
  /// daily one); null if the server refuses or can't be asked.
  Future<DailyTicketDto?> play(String session);

  /// The player's current match; null if the server refuses or can't be
  /// asked.
  Future<RankedMatchDto?> match(String session);

  /// The ranked standings, this week's or all time; null if the server
  /// refuses or can't be asked.
  Future<List<RankedStandingRowDto>?> standings(
    String session, {
    required bool allTime,
  });
}
