import '../card.dart';

/// What decided a trick: what C.4 teaches.
enum TrickReason {
  /// A fail card was led and no one else played its suit or trump: the led
  /// card wins, however low.
  nobodyFollowed,

  /// A fail card was led, others followed, no trump: the highest card of
  /// the led suit wins.
  highestOfSuit,

  /// A fail card was led and someone played trump: the highest trump wins.
  trumped,

  /// Trump was led: the highest trump wins.
  trumpLed,
}

/// A finished trick, in play order (the first card was led), and which
/// card took it. [leader] is the seat that led: 0 is the learner, then
/// clockwise.
typedef TrickQuestion = ({
  List<Card> cards,
  int leader,
  int winner,
  TrickReason reason,
});
