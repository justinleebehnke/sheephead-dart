import '../card.dart';

/// What a player can work out about the trick in front of them from their
/// own view alone.
class PlaySituationDto {
  const PlaySituationDto({
    required this.hand,
    required this.legalCards,
    required this.isLeading,
    required this.isLastToPlay,
    required this.isOnPickingSide,
    required this.isTeammateWinning,
    required this.trickPoints,
    required this.winningCards,
  });

  final List<Card> hand;
  final List<Card> legalCards;
  final bool isLeading;
  final bool isLastToPlay;

  /// True for the picker, a partner, or a stealer.
  final bool isOnPickingSide;

  /// True when the card currently taking the trick belongs to a player the
  /// viewer knows, or as a defender assumes, to be on their side.
  final bool isTeammateWinning;

  /// Points already on the table.
  final int trickPoints;

  /// The legal cards that would take the trick as it stands. Empty when
  /// leading.
  final List<Card> winningCards;
}
