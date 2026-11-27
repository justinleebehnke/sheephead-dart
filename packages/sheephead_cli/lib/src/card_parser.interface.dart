import 'package:sheephead_engine/sheephead_engine.dart';

abstract interface class ICardParser {
  /// Reads card shorthand — rank then suit letter, like `QC`, `7D`, `10H` —
  /// or null when [text] is not a card.
  Card? parse(String text);

  /// Space-separated shorthand; null if any part is not a card.
  List<Card>? parseAll(String text);
}
