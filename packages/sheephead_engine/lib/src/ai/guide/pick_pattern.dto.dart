/// A hand shape worth picking on, from the beginner's strategy guide.
class PickPatternDto {
  const PickPatternDto({required this.description, required this.isStrong});

  /// Reads after "You hold …", e.g. "two of the top three trump".
  final String description;

  /// Strong patterns are worth picking from any seat; light ones only from
  /// a good seat.
  final bool isStrong;
}
