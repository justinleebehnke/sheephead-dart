enum SeatKind { open, human, ai }

class SeatDto {
  const SeatDto({
    required this.kind,
    required this.name,
    this.isConnected = false,
    this.isAutopilot = false,
  });
  final SeatKind kind;

  /// The player's name, the AI kind, or empty for an open seat.
  final String name;

  /// For a person: connected right now. AIs always are.
  final bool isConnected;

  /// The computer is playing this person's seat while they are away.
  final bool isAutopilot;
}
