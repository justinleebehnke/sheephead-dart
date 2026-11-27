enum SeatKind { open, human, ai }

class SeatDto {
  const SeatDto({required this.kind, required this.name});
  final SeatKind kind;

  /// The player's name, the AI kind, or empty for an open seat.
  final String name;
}
