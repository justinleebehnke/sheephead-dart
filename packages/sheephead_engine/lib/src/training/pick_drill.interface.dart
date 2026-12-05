import 'pick_question.dart';

/// Pick or pass: one hand at a time, judged against the AI.
abstract interface class IPickDrill {
  /// The hand to decide on, or null once the drill is finished.
  PickQuestion? get current;

  /// Hands still to decide on, the current one included.
  int get remaining;

  /// Answers that differ from the AI's.
  int get mistakes;

  /// Picks or passes the current hand and moves on. Returns whether it
  /// matches the AI; after the last hand it does nothing and returns false.
  bool answer({required bool isPick});
}
