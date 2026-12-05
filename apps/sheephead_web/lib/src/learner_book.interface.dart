/// The learners on this device and each one's stars in the training path.
/// No account: progress is kept on the device.
abstract interface class ILearnerBook {
  List<String> get learners;
  void add(String name);
  void remove(String name);

  /// Best stars [learner] has earned on [lesson]; 0 if never finished.
  int stars(String learner, String lesson);

  /// Keeps [stars] if it beats the learner's best on [lesson].
  void record(String learner, String lesson, int stars);

  /// The first lesson is always open; each next one opens at 2 stars on
  /// the required lesson before it (optional ones are skipped over), or
  /// all of them with unlock everything.
  bool isUnlocked(String learner, String lesson);

  bool isUnlockAll(String learner);
  void setUnlockAll(String learner, {required bool isOn});

  /// Clears the learner's stars and unlock everything.
  void reset(String learner);
}
