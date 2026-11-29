/// The kinds of AI the engine can seat.
enum AiKind {
  random,

  /// The principled AI: plays by rules found and tested by simulation, and
  /// explains every decision (see `AI_PRINCIPLES.md`).
  rules,
  passive,
}
