/// A tournament: the same deals, in the same seats, for everyone who
/// enters, played until its deadline.
class TournamentDto {
  const TournamentDto({
    required this.id,
    required this.name,
    required this.startsAt,
    required this.endsAt,
    required this.seeds,
  });

  /// Chosen by the maintainer, e.g. "2027-01-gaylord".
  final String id;
  final String name;

  /// When play opens and closes, as ISO-8601 UTC times.
  final String startsAt;
  final String endsAt;

  /// Each hand's deal, in order; hand n is played from seat (n − 1) % 4.
  final List<int> seeds;
}

/// A player's place in a tournament: its name and deadline, how many hands
/// it has, how many they finished, and their points.
class TournamentProgressDto {
  const TournamentProgressDto({
    required this.name,
    required this.endsAt,
    required this.isOpen,
    required this.length,
    required this.played,
    required this.points,
  });
  final String name;
  final String endsAt;

  /// Before the deadline.
  final bool isOpen;
  final int length;
  final int played;
  final int points;
}

/// One row of a tournament's standings.
class TournamentStandingRowDto {
  const TournamentStandingRowDto({
    required this.place,
    required this.email,
    required this.played,
    required this.points,
    required this.isMe,
    this.aiName,
  });
  final int place;

  /// Empty for an AI.
  final String email;
  final int played;
  final int points;
  final bool isMe;

  /// The AI's name when this is one of our AIs' own entries, else null.
  final String? aiName;
}
