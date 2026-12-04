/// The kinds of AI the engine can seat.
enum AiKind {
  random,

  /// The principled AI: plays by rules found and tested by simulation, and
  /// explains every decision (see `AI_PRINCIPLES.md`).
  rules,
  passive,

  /// A beginner: the rules AI, except that a quarter of its picks and
  /// cards are random. The friendly yardstick for the daily match.
  novice,

  /// The rules AI's picking, burying and stealing, with card play by a
  /// network trained on look-ahead play (s2_c in `AI_PRINCIPLES.md`). It
  /// plays stronger but cannot explain its cards.
  strongest,
}
