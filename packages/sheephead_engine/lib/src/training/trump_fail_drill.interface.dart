import '../card.dart';

/// The trump-or-fail drill: one card at a time, called trump or fail.
abstract interface class ITrumpFailDrill {
  /// The card to call, or null once the drill is finished.
  Card? get current;

  /// Cards still to call, the current one included.
  int get remaining;

  int get mistakes;

  /// Calls the current card and moves on to the next. Returns whether the
  /// call was right; after the last card it does nothing and returns false.
  bool answer({required bool isTrump});
}
