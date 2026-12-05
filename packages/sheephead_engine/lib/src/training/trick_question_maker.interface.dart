import 'trick_question.dart';

/// Makes "who won the trick?" questions covering every [TrickReason].
abstract interface class ITrickQuestionMaker {
  List<TrickQuestion> make(int count);
}
