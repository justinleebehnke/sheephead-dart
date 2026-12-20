import '../../card.dart';
import '../../command.dto.dart';
import '../../player_id.dart';
import '../advice.dto.dart';
import 'card_names.interface.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Your side has the trick for sure: schmear your richest card.
class SafeSchmear implements IPlayPrinciple {
  const SafeSchmear(
    this._values,
    this._names, {
    this.isTenFirst = false,
    this.isTrumpCounted = false,
    this.partnerDoubtLimit,
  });

  /// A defender trusts a "friend" with points only if that player's chance
  /// of being the hidden partner is at most this percent: thou shalt not
  /// risk thine only schmear. Null trusts every friend (under test).
  final int? partnerDoubtLimit;

  final ICardValues _values;

  /// Schmear a ten before an ace: the ace might still take a trick later
  /// (under test).
  final bool isTenFirst;

  /// Count trump: a friend's trump winner is safe once everyone still to
  /// play has shown out of trump (under test).
  final bool isTrumpCounted;
  final ICardNames _names;

  /// Whether a defender may count on [friend] while the partner is hidden.
  bool _isTrusted(TableReadDto read, PlayerId friend) {
    final limit = partnerDoubtLimit;
    if (limit == null ||
        read.role != PlayRole.defender ||
        read.isPartnerRevealed) {
      return true;
    }
    final odds = read.partnerEstimates
        .where((e) => e.playerId == friend)
        .firstOrNull;
    return odds == null || odds.percent <= limit;
  }

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (winning == null || !read.friends.contains(winning.playerId)) {
      return null;
    }
    if (!_isTrusted(read, winning.playerId)) return null;
    final isLast = read.playersAfter.isEmpty;
    final onlyFriendsBehind = read.playersAfter.every(
      (p) => read.friends.contains(p) && _isTrusted(read, p),
    );
    final isSafeByCount =
        isTrumpCounted && read.isWinnerSafe && !read.isWinnerUnbeatable;
    if (!isLast &&
        !read.isWinnerUnbeatable &&
        !onlyFriendsBehind &&
        !isSafeByCount) {
      return null;
    }
    final richest = _values.richest(read.legalCards);
    final tens = [
      for (final c in read.legalCards)
        if (c.rank == Rank.ten && !_values.isTrump(c)) c,
    ];
    final isAceKept =
        isTenFirst &&
        richest.rank == Rank.ace &&
        !_values.isTrump(richest) &&
        tens.isNotEmpty;
    final card = isAceKept ? tens.first : richest;
    final why = isLast
        ? 'You play last and a friend\'s ${winning.card.label} is winning: the trick is yours.'
        : isSafeByCount
        ? 'A friend\'s ${winning.card.label} is winning, and everyone still '
              'to play has shown out of trump, so nobody can beat it.'
        : read.isWinnerUnbeatable
        ? 'A friend\'s ${winning.card.label} is winning and no card still out can beat it.'
        : 'A friend\'s ${winning.card.label} is winning and only friends play after you.';
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Schmear ${_names.name(card, read.legalCards)}',
      reasons: [
        why,
        if (_values.points(card) > 0)
          'Get points home when you are sure: the ${card.label} adds '
              '${_values.points(card)} points to your side.'
        else
          'You have no points to add, so play your least useful card.',
        if (_isCostlyTrump(card, read.legalCards))
          'But the ${card.label} is a trump that could still win a trick '
              'later; you give that up for ${_values.points(card)} points.',
        if (isAceKept)
          'Schmear the ten before the ace: they are almost the same points, '
              'and the ${richest.label} might still take a trick later.',
        ?_names.sameNote(card, read.legalCards),
        if (read.role == PlayRole.defender && !read.isPartnerRevealed)
          'Unsure who is who? The picker is your enemy, and whoever beats '
              'the picker is your friend.',
      ],
    );
  }

  /// [card] is a queen or better (the Q♣, the 7♦ in Spitzer, any queen)
  /// and a card below the queens could be played instead.
  bool _isCostlyTrump(Card card, List<Card> legal) {
    final lowestQueen = _values.trumpRank(
      const Card(Suit.diamonds, Rank.queen),
    );
    bool isHigh(Card c) {
      final r = _values.trumpRank(c);
      return r != null && lowestQueen != null && r >= lowestQueen;
    }

    return isHigh(card) && legal.any((c) => !isHigh(c));
  }
}
