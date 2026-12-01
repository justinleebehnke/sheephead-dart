enum TableSeatKind { open, human, ai }

/// Who sits in one seat at an online table, as every player there sees it.
class TableSeatDto {
  const TableSeatDto({
    required this.seat,
    required this.kind,
    required this.name,
    required this.isConnected,
    this.isAutopilot = false,
  });

  final int seat;
  final TableSeatKind kind;

  /// The player's name, the AI kind, or empty for an open seat.
  final String name;

  /// For a person: whether they are connected right now. AIs always are.
  final bool isConnected;

  /// The computer is playing this seat for its player, who stepped away.
  final bool isAutopilot;
}
