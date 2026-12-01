import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Following a trump lead you can't win: among your jacks and lower trump,
/// give away the fewest points, even with a higher one (a jack rather than
/// the A♦); among equals, keep the higher. Queens and the 7♦ are kept. (Found by the
/// trained network: it replaces "play your lowest trump", which handed over
/// the A♦ and 10♦.)
class ShedFewestTrumpPoints implements IPlayPrinciple {
  const ShedFewestTrumpPoints(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.trick.isEmpty || !_values.isTrump(read.trick.first.card)) {
      return null;
    }
    if (!read.legalCards.every(_values.isTrump)) return null;
    final lowest = _values.weakest(read.legalCards);
    // Queens and the 7♦ win tricks later: never give one up to save points.
    final low = [
      for (final c in read.legalCards)
        if (c.rank != Rank.queen && c.rank != Rank.seven) c,
    ];
    final card = low.isEmpty ? lowest : _values.cheapest(low);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Play the ${card.label}',
      reasons: [
        'You must follow trump and you can\'t win this trick, so give the '
            'other side as few points as you can.',
        if (card != lowest && _values.points(lowest) > _values.points(card))
          'The ${card.label} (${_values.points(card)}) gives away fewer points '
              'than your lowest trump, the ${lowest.label} '
              '(${_values.points(lowest)}), and still keeps your best trump.'
        else
          'The ${card.label} is your lowest trump and gives away the fewest '
              'points (${_values.points(card)}).',
      ],
    );
  }
}
