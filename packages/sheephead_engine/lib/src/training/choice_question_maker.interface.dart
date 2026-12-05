import 'choice_question.dart';

/// Makes the questions of one multiple-choice lesson.
abstract interface class IChoiceQuestionMaker {
  List<ChoiceQuestion> make(int count);
}
