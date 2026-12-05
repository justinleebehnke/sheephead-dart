import 'trick_question.dart';

/// "Who won the trick?": one finished trick at a time.
abstract interface class ITrickDrill {
  /// The trick to judge, or null once the drill is finished.
  TrickQuestion? get current;

  /// Tricks still to judge, the current one included.
  int get remaining;

  int get mistakes;

  /// Picks the card at [index] (in play order) as the winner and moves on.
  /// Returns whether it was right; after the last trick it does nothing
  /// and returns false.
  bool answer(int index);
}
