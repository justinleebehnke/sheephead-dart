import 'choice_question.dart';

/// A multiple-choice drill: one question at a time.
abstract interface class IChoiceDrill {
  /// The question to answer, or null once the drill is finished.
  ChoiceQuestion? get current;

  /// Questions still to answer, the current one included.
  int get remaining;

  int get mistakes;

  /// Chooses the option at [index] and moves on. Returns whether it was
  /// right; after the last question it does nothing and returns false.
  bool answer(int index);
}
