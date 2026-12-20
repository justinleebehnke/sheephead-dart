/// One row of the human ranked standings (Epic K.7d).
class HumanStandingRowDto {
  const HumanStandingRowDto({
    required this.place,
    required this.email,
    required this.rating,
    required this.matches,
    required this.isProvisional,
    required this.isMe,
  });
  final int place;
  final String email;
  final double rating;

  /// Finished matches the rating is over.
  final int matches;

  /// Too few matches yet for the rating to say much.
  final bool isProvisional;
  final bool isMe;
}
