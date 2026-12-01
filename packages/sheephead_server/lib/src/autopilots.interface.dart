/// The computer playing a seat while its player is away. Every move it
/// makes is kept, like the player's own.
abstract interface class IAutopilots {
  /// The computer starts playing [seat]; it acts at once if the game is
  /// waiting on that seat.
  void engage(int seat);

  /// As [engage], for a table rebuilt after a restart: the journal already
  /// says the computer is playing [seat].
  void resume(int seat);

  /// The player is back: the computer stops playing [seat].
  void release(int seat);

  bool isEngaged(int seat);

  /// The computer makes just the decision [seat] is on now (their time ran
  /// out), and the seat stays theirs.
  void playOnce(int seat);
}
