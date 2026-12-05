import '../../card.dart';

/// The AI's bury and chop judgement, shared by its bury advisor and the
/// bury lessons.
abstract interface class IBuryJudge {
  /// Higher is a better [pair] to bury from [hand].
  int score(List<Card> pair, List<Card> hand);

  /// What the six [kept] cards count toward chopping.
  int chopCount(List<Card> kept);

  /// The count the kept cards need to chop, by the picker's seat (0 first
  /// to choose, 3 last).
  int chopNeed(int seat);
}
