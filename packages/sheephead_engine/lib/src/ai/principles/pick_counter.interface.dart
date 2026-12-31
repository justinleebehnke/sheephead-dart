import '../../card.dart';

/// The pick count: what each card is worth toward picking or stealing, and
/// the count each needs. Seats are 0 (first to choose) to 3 (last).
abstract interface class IPickCounter {
  /// What [card] adds to the count toward picking; the partner card is left
  /// out (0), and holding it raises [need] instead.
  int value(Card card);

  /// What [card] adds to the count toward stealing.
  int stealValue(Card card);

  /// The count [seat] needs to pick with [hand], which matters only for
  /// whether it holds the partner card (picking with it is playing alone).
  int need(int seat, List<Card> hand);

  /// [need] at a timid table, where all three others wait for about one more
  /// trump than our AI. The AI plays by it once the table shows it is timid.
  int timidNeed(int seat, List<Card> hand);

  /// The count a hand needs to steal the blind (with no blind seen) from a
  /// picker in [pickerSeat]: 0 to 2, as nobody steals from the last.
  int stealNeed(int pickerSeat);

  /// How [hand] adds up toward picking, step by step, without the total.
  String workings(List<Card> hand);

  /// The scale toward picking, in words, for an explanation.
  String scale();

  /// The scale toward stealing, in words.
  String stealScale();
}
