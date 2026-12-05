import '../../card.dart';

/// The pick count (v10): what each card is worth toward picking, and the
/// count each seat needs. Seats are 0 (first to choose) to 3 (last).
abstract interface class IPickCounter {
  /// What [card] adds to the count in [seat].
  int value(Card card, int seat);

  /// The count [seat] needs to pick.
  int need(int seat);

  /// The count a hand needs to steal the blind (with no blind seen).
  int stealNeed();

  /// The scale in words, for an explanation.
  String scale();
}
