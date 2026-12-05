import 'follow_question.dart';

/// Makes "which cards may you play?" questions covering every situation.
abstract interface class IFollowQuestionMaker {
  List<FollowQuestion> make(int count);
}
