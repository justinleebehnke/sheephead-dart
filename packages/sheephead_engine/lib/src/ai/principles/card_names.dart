import 'dart:math';

import '../../card.dart';
import 'card_names.interface.dart';
import 'card_values.interface.dart';

/// Fail cards of the same rank are equal for a principle that chooses by
/// points or power: only their suit differs. Trump are never equal.
class CardNames implements ICardNames {
  const CardNames(this._values, {this.isShortSuitPreferred = false});

  final ICardValues _values;

  /// Of equal cards, play the one from the shortest suit, to get out of it
  /// and be able to trump it.
  final bool isShortSuitPreferred;

  List<Card> _equals(Card card, List<Card> options) => [
    card,
    if (!_values.isTrump(card))
      for (final other in options)
        if (other != card && !_values.isTrump(other) && other.rank == card.rank)
          other,
  ];

  String _list(List<Card> cards) {
    final named = [for (final c in cards) 'the ${c.label}'];
    if (named.length == 1) return named.single;
    return '${named.take(named.length - 1).join(', ')} or ${named.last}';
  }

  @override
  String name(Card card, List<Card> options) => _list(_equals(card, options));

  @override
  String? sameNote(Card card, List<Card> options) {
    final same = _equals(card, options);
    if (same.length == 1) return null;
    final named = [for (final c in same) 'the ${c.label}'];
    final both = '${named.take(named.length - 1).join(', ')} and ${named.last}';
    final pick = same.length == 2 ? 'either' : 'any of them';
    return '${both[0].toUpperCase()}${both.substring(1)} are equal here: '
        '$pick will do.';
  }

  @override
  ({Card card, String? why}) prefer(
    Card card,
    List<Card> options,
    List<Card> hand,
  ) {
    final same = _equals(card, options);
    if (!isShortSuitPreferred || same.length == 1) {
      return (card: card, why: null);
    }
    int length(Suit suit) =>
        hand.where((c) => !_values.isTrump(c) && c.suit == suit).length;
    final shortest = same.map((c) => length(c.suit)).reduce(min);
    final best = [
      for (final c in same)
        if (length(c.suit) == shortest) c,
    ];
    if (best.length > 1) return (card: card, why: null);
    final pick = best.single;
    final others = [
      for (final c in same)
        if (c != pick) 'the ${c.label}',
    ];
    final suit = pick.suit.name.substring(0, pick.suit.name.length - 1);
    return (
      card: pick,
      why: shortest == 1
          ? 'The ${pick.label} rather than ${others.join(' or ')}: it is your '
                'last $suit, so you will be out of ${pick.suit.name} and able '
                'to trump them.'
          : 'The ${pick.label} rather than ${others.join(' or ')}: '
                '${pick.suit.name} is your shortest suit, and getting out of '
                'it lets you trump it sooner.',
    );
  }
}
