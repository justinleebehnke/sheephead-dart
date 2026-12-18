/// A player's place in the current tournament.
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

  /// The deadline, as an ISO-8601 UTC time.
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
    required this.name,
    required this.played,
    required this.points,
    required this.isMe,
  });
  final int place;
  final String name;
  final int played;
  final int points;
  final bool isMe;
}
