import 'daily_match.dto.dart';
import 'tournament.dto.dart';

/// The server's tournaments.
abstract interface class ITournament {
  /// The player's place in the current tournament; null if there is none,
  /// or the server refuses or can't be asked.
  Future<TournamentProgressDto?> progress(String session);

  /// A seat at the player's next hand; null if refused.
  Future<DailyTicketDto?> play(String session);

  /// The current tournament's standings; null if refused.
  Future<List<TournamentStandingRowDto>?> standings(String session);
}
