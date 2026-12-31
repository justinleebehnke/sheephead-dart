import 'tournament.dto.dart';

/// One of our AIs' own entry in a tournament.
abstract interface class ITournamentAi {
  /// How the standings name it.
  String get name;

  /// The AI's points over every hand of [tournament], each played from the
  /// seat the players have.
  int points(TournamentDto tournament);
}
