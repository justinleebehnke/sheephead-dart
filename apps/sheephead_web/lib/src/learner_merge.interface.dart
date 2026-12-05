/// Brings together two copies of the learners' progress (the device's and
/// the account's), as kept by `LearnerBook`.
abstract interface class ILearnerMerge {
  /// Every learner of either; each lesson keeps its best stars, and
  /// "unlock everything" is on if either has it on.
  Map<String, Object?> merge(Map<String, Object?> a, Map<String, Object?> b);
}
