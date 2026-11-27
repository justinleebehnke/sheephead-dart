import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_parser.interface.dart';

class CardParser implements ICardParser {
  const CardParser();

  @override
  Card? parse(String text) {
    if (text.length < 2) return null;
    final rank = switch (text.substring(0, text.length - 1).toUpperCase()) {
      '7' => Rank.seven,
      '8' => Rank.eight,
      '9' => Rank.nine,
      '10' => Rank.ten,
      'J' => Rank.jack,
      'Q' => Rank.queen,
      'K' => Rank.king,
      'A' => Rank.ace,
      _ => null,
    };
    final suit = switch (text[text.length - 1].toUpperCase()) {
      'C' => Suit.clubs,
      'D' => Suit.diamonds,
      'H' => Suit.hearts,
      'S' => Suit.spades,
      _ => null,
    };
    if (rank == null || suit == null) return null;
    return Card(suit, rank);
  }

  @override
  List<Card>? parseAll(String text) {
    final cards = <Card>[];
    for (final part in text.split(RegExp(r'\s+'))) {
      if (part.isEmpty) continue;
      final card = parse(part);
      if (card == null) return null;
      cards.add(card);
    }
    return cards;
  }
}
