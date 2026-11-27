enum SeatKind { open, human, ai }

class SeatDto {
  const SeatDto({
    required this.kind,
    required this.name,
    this.isConnected = false,
  });
  final SeatKind kind;

  /// The player's name, the AI kind, or empty for an open seat.
  final String name;

  /// For a person: connected right now. AIs always are.
  final bool isConnected;
}
