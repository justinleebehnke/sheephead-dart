import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A friend is winning a rich trick but an enemy still plays after you:
/// cover it with a top trump so it holds.
class CoverFriend implements IPlayPrinciple {
  const CoverFriend(
    this._values, {
    this.minPoints = 10,
    this.minTrumpRank = 10,
    this.isFailLeadOnly = false,
    this.isTrumpCounted = false,
  });

  final ICardValues _values;
  final int minPoints;

  /// Only cover with a trump this high in the order (the top four in
  /// Spitzer).
  final int minTrumpRank;

  /// Only cover on a fail lead; on a trump lead, give little instead
  /// (found by the trained network; under test).
  final bool isFailLeadOnly;

  /// Count trump: a winner nobody still to play can beat needs no cover
  /// (under test).
  final bool isTrumpCounted;

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (winning == null || !read.friends.contains(winning.playerId)) {
      return null;
    }
    if (isTrumpCounted && read.isWinnerSafe) return null;
    if (isFailLeadOnly && _values.isTrump(read.trick.first.card)) return null;
    final enemyBehind = read.playersAfter.any((p) => !read.friends.contains(p));
    if (!enemyBehind || read.winningCards.isEmpty) return null;
    if (read.trickPoints < minPoints) return null;
    final card = _values.strongest(read.winningCards);
    final rank = _values.trumpRank(card);
    if (rank == null || rank < minTrumpRank) return null;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Cover with the ${card.label}',
      reasons: [
        'A friend\'s ${winning.card.label} is winning ${read.trickPoints} '
            'points, but an enemy still plays after you and could take it.',
        'Cover it with the ${card.label}, a top trump, so the trick holds '
            'for your side.',
      ],
    );
  }
}
