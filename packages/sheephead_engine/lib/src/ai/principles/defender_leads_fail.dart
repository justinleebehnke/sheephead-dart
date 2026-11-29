import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A defender on lead never bleeds friends of trump: lead a fail card. Long
/// suit through the picker, short suit when the picker plays last; a suit
/// led before is good again (a friend may trump it); points go out only
/// when the picker doesn't play last.
class DefenderLeadsFail implements IPlayPrinciple {
  const DefenderLeadsFail(this._values);

  final ICardValues _values;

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
    final card = read.isPickerLast
        ? _values.cheapest(pool)
        : _values.richest(pool);

    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'On defense, lead fail, not trump: your side has few trump, and '
            'leading it would bleed your friends\' trump to the picker.',
        if (read.isPickerLast)
          'The picker plays last to this trick, so lead from your shortest '
              'suit and give nothing away: the picker gets to see every card '
              'before deciding.'
        else
          'The picker plays before your friends here, so lead your longest '
              'suit through the picker: a friend behind may be out of it and '
              'trump in.',
        if (again.isNotEmpty)
          '${card.suit.name[0].toUpperCase()}${card.suit.name.substring(1)} '
              'has been led before, so a friend may already be out of it and '
              'able to trump.',
        if (!read.isPickerLast && _values.points(card) > 0)
          'The ${card.label} carries ${_values.points(card)} points for your '
              'side if a friend takes the trick.',
      ],
    );
  }
}
