import 'tournament.dto.dart';

/// What a player gets on asking to play the tournament.
sealed class TournamentPlayResult {
  const TournamentPlayResult();
}

/// Seated at the table for their next hand.
final class TournamentSeat extends TournamentPlayResult {
  const TournamentSeat({
    required this.code,
    required this.token,
    required this.seat,
    required this.hand,
  });
  final String code;
  final String token;
  final int seat;

  /// Which of the tournament's hands this is, from 1.
  final int hand;
}

/// No tournament has started.
final class NoTournament extends TournamentPlayResult {
  const NoTournament();
}

/// The tournament's deadline has passed.
final class TournamentClosed extends TournamentPlayResult {
  const TournamentClosed();
}

/// The player has played every hand.
final class TournamentFinished extends TournamentPlayResult {
  const TournamentFinished();
}

/// The server holds as many tables as it is allowed.
final class TournamentTablesFull extends TournamentPlayResult {
  const TournamentTablesFull();
}

/// Seats each player at the current tournament's hands in turn.
abstract interface class ITournamentTables {
  /// Seats the player at their next hand, or back at the one they left.
  TournamentPlayResult play(String email);

  /// How the player stands in the current tournament; null if none.
  TournamentProgressDto? progress(String email);

  /// Everyone who has entered the current tournament: those who played
  /// every hand first, each group by points. The top ten, [email]
  /// with those either side, and always our AIs, which play every hand.
  List<TournamentStandingRowDto> standings(String email);
}
