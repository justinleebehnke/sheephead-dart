import 'card.dart';
import 'trick_play.dart';

abstract interface class ITrickResolver {
  /// The seat index of the player whose card takes [trick].
  int winner(List<TrickPlay> trick);

  /// Whether [challenger], played later, beats [defender] in a trick that
  /// [lead] opened.
  bool beats(Card challenger, Card defender, Card lead);
}
