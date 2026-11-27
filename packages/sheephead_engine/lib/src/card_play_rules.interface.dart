import 'card.dart';
import 'trick_play.dart';

abstract interface class ICardPlayRules {
  /// The cards of [hand] that may legally be played onto [trick].
  List<Card> legalCards(List<Card> hand, List<TrickPlay> trick);
}
