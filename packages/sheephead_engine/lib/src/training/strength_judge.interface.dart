import '../card.dart';

/// Which of two cards is stronger, when that holds whatever was led.
abstract interface class IStrengthJudge {
  /// The stronger card, or null when it depends on the lead (two fail
  /// cards of different suits). Such a pair is never asked in training.
  Card? stronger(Card a, Card b);
}
