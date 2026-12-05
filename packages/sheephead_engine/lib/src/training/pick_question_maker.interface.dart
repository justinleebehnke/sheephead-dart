import 'pick_question.dart';

/// Makes questions that rank three hands by picking risk, for a level.
abstract interface class IPickQuestionMaker {
  List<PickQuestion> make(PickLevel level, int count);
}
