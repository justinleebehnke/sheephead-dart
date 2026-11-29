import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A Leaster: fewest points wins. Lead low; duck under the trick with your
/// most dangerous card, handing points to whoever takes it; when you must
/// win, win with your strongest card that carries the fewest points.
class LeasterPlay implements IPlayPrinciple {
  const LeasterPlay(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (!read.isLeaster) return null;
    final winning = read.winning;
    if (winning == null) {
      final card = _values.weakest(read.legalCards);
      return _advice(read, card, 'Lead the ${card.label}', [
        'In a Leaster the fewest points wins, so you want to lose tricks.',
        'Lead your weakest card, the ${card.label}: someone else will '
            'almost surely take it.',
      ]);
    }
    final losing = [
      for (final c in read.legalCards)
        if (!read.winningCards.contains(c)) c,
    ];
    if (losing.isNotEmpty) {
      final card = _values.richest(losing);
      return _advice(read, card, 'Play the ${card.label}', [
        'In a Leaster the fewest points wins: let the '
            '${winning.card.label} take this trick.',
        'The ${card.label} stays under it. ${_values.points(card) > 0 ? 'Its ${_values.points(card)} points go to whoever takes the trick, not to you.' : 'It gets rid of a card that might win a trick later.'}',
      ]);
    }
    final fewest = read.winningCards
        .map(_values.points)
        .reduce((a, b) => a < b ? a : b);
    final strongest = _values.strongest([
      for (final c in read.winningCards)
        if (_values.points(c) == fewest) c,
    ]);
    return _advice(read, strongest, 'Play the ${strongest.label}', [
      'Every card you hold wins this trick, so take it with the fewest '
          'points.',
      'The ${strongest.label} also uses up a strong card that could win '
          'another trick later.',
    ]);
  }

  AdviceDto _advice(
    TableReadDto read,
    Card card,
    String summary,
    List<String> reasons,
  ) => AdviceDto(
    command: PlayCardCommandDto(playerId: read.playerId, card: card),
    summary: summary,
    reasons: reasons,
  );
}
