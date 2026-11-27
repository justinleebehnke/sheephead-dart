import 'package:sheephead_engine/sheephead_engine.dart';

/// Card shorthand for tests: rank then suit letter, e.g. `QC`, `7D`, `10H`.
Card card(String text) {
  final rank = switch (text.substring(0, text.length - 1)) {
    '7' => Rank.seven,
    '8' => Rank.eight,
    '9' => Rank.nine,
    '10' => Rank.ten,
    'J' => Rank.jack,
    'Q' => Rank.queen,
    'K' => Rank.king,
    'A' => Rank.ace,
    final other => throw ArgumentError('Unknown rank "$other" in "$text"'),
  };
  final suit = switch (text[text.length - 1]) {
    'C' => Suit.clubs,
    'D' => Suit.diamonds,
    'H' => Suit.hearts,
    'S' => Suit.spades,
    final other => throw ArgumentError('Unknown suit "$other" in "$text"'),
  };
  return Card(suit, rank);
}

/// Space-separated shorthand, e.g. `cards('QC 7D 10H')`.
List<Card> cards(String text) => [
  for (final part in text.split(' '))
    if (part.isNotEmpty) card(part),
];
