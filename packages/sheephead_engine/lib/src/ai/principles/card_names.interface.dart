import '../../card.dart';

/// Names the card a principle chose, together with any of the options that
/// would do exactly as well, so an explanation never pretends one of two
/// equal cards is special.
abstract interface class ICardNames {
  /// "the 9♠", or "the 9♠ or the 9♥" when another option is just as good.
  String name(Card card, List<Card> options);

  /// A sentence saying the equal cards are interchangeable; null when the
  /// card has no equal among [options].
  String? sameNote(Card card, List<Card> options);

  /// Of the options equal to [card], the one to play holding [hand], and
  /// why it beats the others; `why` is null when they really are equal.
  ({Card card, String? why}) prefer(
    Card card,
    List<Card> options,
    List<Card> hand,
  );
}
