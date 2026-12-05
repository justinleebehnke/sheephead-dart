import '../card.dart';

/// Why a hand may play what it may onto a lead: what C.3 teaches.
enum FollowReason {
  /// Trump was led and the hand holds trump: it must play trump.
  followTrump,

  /// Trump was led and the hand holds none: any card.
  noTrump,

  /// A fail suit was led and the hand holds it: it must follow.
  followSuit,

  /// As [followSuit], but the hand also holds a Q or J of that suit, which
  /// is trump and may not follow.
  queenJackIsTrump,

  /// A fail suit was led and the hand holds only a Q or J of that suit
  /// (trump, not the suit): any card.
  onlyQueenJackOfSuit,

  /// A fail suit was led and the hand holds none of it: any card.
  noSuit,
}

/// One question: the card led, a hand, and the cards it may play.
typedef FollowQuestion = ({
  Card lead,
  List<Card> hand,
  List<Card> legal,
  FollowReason reason,
});
