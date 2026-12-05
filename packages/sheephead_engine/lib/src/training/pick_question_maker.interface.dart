import 'pick_question.dart';

/// Makes pick-or-pass questions for a level, half picks and half passes.
abstract interface class IPickQuestionMaker {
  List<PickQuestion> make(PickLevel level, int count);
}
