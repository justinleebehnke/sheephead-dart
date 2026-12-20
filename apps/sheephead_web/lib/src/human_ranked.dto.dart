/// One row of the human ranked standings.
class HumanStandingRowDto {
  const HumanStandingRowDto({
    required this.place,
    required this.name,
    required this.rating,
    required this.matches,
    required this.isProvisional,
    required this.isMe,
  });
  final int place;
  final String name;
  final double rating;
  final int matches;
  final bool isProvisional;
  final bool isMe;
}
