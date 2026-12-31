import 'tournament.dto.dart';

/// Keeps the tournaments the maintainer creates.
abstract interface class ITournamentDesk {
  /// Creates a tournament from [json] ({id, name, startsAt, endsAt}) if
  /// [token] is the maintainer's, dealing its hands afresh. One already
  /// created takes the new name and times and keeps its hands. Whether it was
  /// taken.
  bool create(String token, Object? json);

  /// The tournament started most recently: open, or over with its results
  /// still shown. Null before the first starts.
  TournamentDto? current();
}
