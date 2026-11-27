import 'card.dart';

/// Named trump orders, strongest card first. A trump order is plain data: a
/// card is trump exactly when it appears in the list, and it beats every card
/// listed after it.
abstract final class TrumpOrders {
  static const List<Card> standard = [
    Card(Suit.clubs, Rank.queen),
    Card(Suit.spades, Rank.queen),
    Card(Suit.hearts, Rank.queen),
    Card(Suit.diamonds, Rank.queen),
    Card(Suit.clubs, Rank.jack),
    Card(Suit.spades, Rank.jack),
    Card(Suit.hearts, Rank.jack),
    Card(Suit.diamonds, Rank.jack),
    Card(Suit.diamonds, Rank.ace),
    Card(Suit.diamonds, Rank.ten),
    Card(Suit.diamonds, Rank.king),
    Card(Suit.diamonds, Rank.nine),
    Card(Suit.diamonds, Rank.eight),
    Card(Suit.diamonds, Rank.seven),
  ];

  /// Spitzer: the 7♦ is the second-highest card, immediately behind the Q♣.
  static const List<Card> spitzer = [
    Card(Suit.clubs, Rank.queen),
    Card(Suit.diamonds, Rank.seven),
    Card(Suit.spades, Rank.queen),
    Card(Suit.hearts, Rank.queen),
    Card(Suit.diamonds, Rank.queen),
    Card(Suit.clubs, Rank.jack),
    Card(Suit.spades, Rank.jack),
    Card(Suit.hearts, Rank.jack),
    Card(Suit.diamonds, Rank.jack),
    Card(Suit.diamonds, Rank.ace),
    Card(Suit.diamonds, Rank.ten),
    Card(Suit.diamonds, Rank.king),
    Card(Suit.diamonds, Rank.nine),
    Card(Suit.diamonds, Rank.eight),
  ];
}
