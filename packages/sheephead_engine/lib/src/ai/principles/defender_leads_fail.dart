import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_names.interface.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A defender on lead never bleeds friends of trump: lead a fail card. Long
/// suit through the picker, short suit when the picker plays last; a suit
/// led before is good again (a friend may trump it); points go out only
/// when the picker doesn't play last.
class DefenderLeadsFail implements IPlayPrinciple {
  const DefenderLeadsFail(
    this._values,
    this._names, {
    this.isLowestLed = false,
  });

  final ICardValues _values;

  /// Always lead the lowest card of the chosen suit, keeping the higher one
  /// for when the suit comes back (under test).
  final bool isLowestLed;
  final ICardNames _names;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.defender || read.trick.isNotEmpty) return null;
    final fails = [
      for (final c in read.legalCards)
        if (!_values.isTrump(c)) c,
    ];
    if (fails.isEmpty) return null;
    int length(Suit s) =>
        read.hand.where((c) => !_values.isTrump(c) && c.suit == s).length;

    final lengths = fails.map((c) => length(c.suit));
    final want = read.isPickerLast
        ? lengths.reduce((a, b) => a < b ? a : b)
        : lengths.reduce((a, b) => a > b ? a : b);
    var pool = [
      for (final c in fails)
        if (length(c.suit) == want) c,
    ];
    final again = [
      for (final c in pool)
        if (read.ledSuits.contains(c.suit)) c,
    ];
    if (again.isNotEmpty) pool = again;
    final card = read.isPickerLast || isLowestLed
        ? _values.cheapest(pool)
        : _values.richest(pool);

    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead ${_names.name(card, pool)}',
      reasons: [
        'On defense, lead fail, not trump: your side has few trump, and '
            'leading it would bleed your friends\' trump to the picker.',
        if (read.isPickerLast)
          'Short to, long through: the picker plays last to this trick, so '
              'lead your shortest suit. Its cards are likely spread evenly '
              'around the table, so your friends can follow, and the picker, '
              'seeing every card first, gets nothing cheap.'
        else
          'Short to, long through: the picker plays before your friends '
              'here, so lead your longest suit through the picker. The picker '
              'is unlikely to hold it and may take it cheaply, but your '
              'friends behind are likely out of it too and can trump over '
              'the picker.',
        if (again.isNotEmpty)
          '${card.suit.name[0].toUpperCase()}${card.suit.name.substring(1)} '
              'has been led before, so a friend may already be out of it and '
              'able to trump.',
        ?_names.sameNote(card, pool),
        if (isLowestLed && !read.isPickerLast)
          'Lead the lowest of the suit: a higher card is unlikely to win '
              'now; keep it for when the suit is led again.',
        if (!read.isPickerLast && !isLowestLed && _values.points(card) > 0)
          'The ${card.label} carries ${_values.points(card)} points for your '
              'side if a friend takes the trick.',
      ],
    );
  }
}
