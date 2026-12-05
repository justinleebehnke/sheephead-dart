import '../card.dart';
import 'follow_question.dart';

/// "Which cards may you play?": one lead and hand at a time.
abstract interface class IFollowDrill {
  /// The question to answer, or null once the drill is finished.
  FollowQuestion? get current;

  /// Questions still to answer, the current one included.
  int get remaining;

  int get mistakes;

  /// Answers with every card [chosen] as playable and moves on. Right only
  /// when it is exactly the legal cards; after the last question it does
  /// nothing and returns false.
  bool answer(Set<Card> chosen);
}
