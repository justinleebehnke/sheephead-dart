/// Every move made at a table, by anyone: people, computer players and
/// autopilot alike.
abstract interface class IMoveLog {
  /// Each accepted move in order: `{seat, command}`, the command as the wire
  /// writes it.
  List<Map<String, Object?>> get moves;
}
