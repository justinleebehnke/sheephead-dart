/// A signed-in player's training progress, kept with their account.
abstract interface class ITrainingSync {
  /// The progress saved for [session]'s player: `{}` when none is saved,
  /// null when the server could not be asked or no one is signed in.
  Future<Map<String, Object?>?> pull(String session);

  /// Saves [progress] for [session]'s player; false if it was not saved.
  Future<bool> push(String session, Map<String, Object?> progress);
}
