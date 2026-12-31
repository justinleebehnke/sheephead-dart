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
    this.likelierPartnerGap,
  });

  /// A defender never schmears to a player likelier than the other to be the
  /// hidden partner by this many points of percent: a reasonable guess. Null
  /// never refuses on this ground.
  final int? likelierPartnerGap;

  /// A defender trusts a "friend" with points only if that player's chance
  /// of being the hidden partner is at most this percent. Null trusts every
  /// friend.
  final int? partnerDoubtLimit;

  final ICardValues _values;

  /// Schmear a ten before an ace: the ace might still take a trick later
  /// (under test).
  final bool isTenFirst;

  /// Count trump: a friend's trump winner is safe once everyone still to
  /// play has shown out of trump (under test).
  final bool isTrumpCounted;
  final ICardNames _names;

  /// Odds above which the hint owns up that the friend might be the partner.
  static const _oddsWorthSaying = 30;

  bool _isDoubtful(TableReadDto read, PlayerId friend) =>
      read.role == PlayRole.defender &&
      !read.isPartnerRevealed &&
      read.partnerEstimates.any(
        (e) => e.playerId == friend && e.percent > _oddsWorthSaying,
      );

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

  bool _isLikelierPartner(TableReadDto read, PlayerId friend) {
    final gap = likelierPartnerGap;
    if (gap == null || read.role != PlayRole.defender) return false;
    if (read.isPartnerRevealed) return false;
    final odds = read.partnerEstimates
        .where((e) => e.playerId == friend)
        .firstOrNull;
    return odds != null &&
        read.partnerEstimates.any(
          (e) => e.playerId != friend && odds.percent - e.percent >= gap,
        );
  }

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (winning == null || !read.friends.contains(winning.playerId)) {
      return null;
    }
    if (!_isTrusted(read, winning.playerId)) return null;
    if (_isLikelierPartner(read, winning.playerId)) return null;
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
    // The trick is less than sure when it hangs on someone who might be the
    // partner, so a queen or better is not staked on it.
    final isRisked =
        _isDoubtful(read, winning.playerId) ||
        read.playersAfter.any((p) => _isDoubtful(read, p)) &&
            onlyFriendsBehind &&
            !read.isWinnerUnbeatable &&
            !isSafeByCount;
    final given = [
      for (final c in read.legalCards)
        if (!isRisked || !_isQueenOrBetter(c)) c,
    ];
    if (given.isEmpty) return null;
    final richest = _values.richest(given);
    final tens = [
      for (final c in given)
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
        : isRisked
        ? 'A friend\'s ${winning.card.label} is winning and nobody after you '
              'is known to be an enemy.'
        : 'A friend\'s ${winning.card.label} is winning and only friends play after you.';
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Schmear ${_names.name(card, read.legalCards)}',
      reasons: [
        why,
        if (_values.points(card) > 0)
          '${isRisked ? 'Get points home' : 'Get points home when you are sure'}'
              ': the ${card.label} adds '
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
        if (isRisked)
          'A friend here might be the picker\'s partner, but holding your '
              'points back costs more in the long run than it saves.'
        else if (read.role == PlayRole.defender && !read.isPartnerRevealed)
          'Unsure who is who? The picker is your enemy, and whoever beats '
              'the picker is your friend.',
      ],
    );
  }

  /// [card] is a queen or better (the Q♣, the 7♦ in Spitzer, any queen)
  /// and a card below the queens could be played instead.
  bool _isCostlyTrump(Card card, List<Card> legal) {
    return _isQueenOrBetter(card) && legal.any((c) => !_isQueenOrBetter(c));
  }

  bool _isQueenOrBetter(Card c) {
    final lowestQueen = _values.trumpRank(
      const Card(Suit.diamonds, Rank.queen),
    );
    final r = _values.trumpRank(c);
    return r != null && lowestQueen != null && r >= lowestQueen;
  }
}
