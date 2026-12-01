import 'card.dart';

/// Puts a hand in display order.
abstract interface class IHandSorter {
  List<Card> sort(List<Card> hand);
}
