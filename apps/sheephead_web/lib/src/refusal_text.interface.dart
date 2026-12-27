import 'package:sheephead_engine/sheephead_engine.dart';

/// Says why a card may not be played.
abstract interface class IRefusalText {
  /// Why [card] does not follow [lead], for a player who can follow it. Short
  /// enough for one line on a small phone, and never names a card to play.
  String text(Card card, {required Card lead});
}
