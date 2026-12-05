/// Each player's training progress (learners and their stars), kept with
/// their account so it follows them to any device.
abstract interface class ITrainingDesk {
  /// The progress [email] saved last, or null if none.
  Map<String, Object?>? progressFor(String email);

  /// Keeps [progress] for [email]; false, and nothing changed, unless it is
  /// a JSON object of a sensible size.
  bool save(String email, Object? progress);
}
