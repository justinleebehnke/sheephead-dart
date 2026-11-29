import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// On lead with a fail ace: lead it, preferably in a suit not yet led.
class LeadFailAce implements IPlayPrinciple {
  const LeadFailAce(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.trick.isNotEmpty) return null;
    final aces = [
      for (final c in read.legalCards)
        if (!_values.isTrump(c) && c.rank == Rank.ace) c,
    ];
    if (aces.isEmpty) return null;
    final fresh = [
      for (final c in aces)
        if (!read.ledSuits.contains(c.suit)) c,
    ];
    final card = (fresh.isNotEmpty ? fresh : aces).first;
    final isFresh = fresh.isNotEmpty;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'A fail ace is the highest card of its suit: led ${isFresh ? 'in a suit nobody has led yet' : 'now'}, it '
            'wins the trick unless someone is out of ${card.suit.name} and trumps it.',
        'It is worth 11 points, so cash it early, before the suit runs out '
            'and it gets trumped.',
        if (read.role == PlayRole.defender)
          'Leading fail, not trump, keeps your side\'s precious few trump '
              'for beating the picker.',
      ],
    );
  }
}
