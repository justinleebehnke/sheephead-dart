import '../card.dart';

/// The points drill: one card at a time, named by what it is worth.
abstract interface class IPointsDrill {
  /// The card to value, or null once the drill is finished.
  Card? get current;

  /// Cards still to value, the current one included.
  int get remaining;

  int get mistakes;

  /// Values the current card at [points] and moves on. Returns whether it
  /// was right; after the last card it does nothing and returns false.
  bool answer(int points);
}
