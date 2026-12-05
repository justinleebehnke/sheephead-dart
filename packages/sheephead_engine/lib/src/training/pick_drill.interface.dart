import 'pick_question.dart';

/// Which of two hands is the safer pick, judged against the AI.
abstract interface class IPickDrill {
  /// The hands to rank, or null once the drill is finished.
  PickQuestion? get current;

  /// Questions still to answer, the current one included.
  int get remaining;

  /// Questions ranked differently from the AI.
  int get mistakes;

  /// Ranks the current hands, [safestFirst] holding their indices, and
  /// moves on. Returns how many pairs are in a different order from the
  /// AI's (0 or 1 for two hands); after the last question it does nothing and returns 0.
  int answer(List<int> safestFirst);
}
