import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A friend's fail card is winning but an enemy still plays after you, and
/// you can't follow suit: trump in yourself (a jack, or your lowest trump)
/// so the enemy can't trump the trick away. (Found by the trained network.)
class TrumpInForFriend implements IPlayPrinciple {
  const TrumpInForFriend(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (winning == null || !read.friends.contains(winning.playerId)) {
      return null;
    }
    if (_values.isTrump(winning.card) || read.isWinnerUnbeatable) return null;
    final enemyBehind = read.playersAfter.any((p) => !read.friends.contains(p));
    if (!enemyBehind) return null;
    final trump = read.legalCards.where(_values.isTrump).toList();
    // Able to follow suit, a player has no trump to play.
    if (trump.isEmpty) return null;
    final jacks = trump.where((c) => c.rank == Rank.jack).toList();
    final card = _values.weakest(jacks.isEmpty ? trump : jacks);
    final rank = _values.trumpRank(card)!;
    final higher = read.outstandingTrump
        .where((c) => _values.trumpRank(c)! > rank)
        .length;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Trump in with the ${card.label}',
      reasons: [
        'A friend\'s ${winning.card.label} is winning, but an enemy still '
            'plays after you and could trump it.',
        if (higher == 0)
          'Trump in yourself with the ${card.label}: it keeps the trick, and '
              'its ${read.trickPoints} points, on your side.'
        else
          'Trump in yourself with the ${card.label}: the enemy now needs a '
              'higher trump to take the trick and its ${read.trickPoints} '
              'points, but $higher trump that beat it '
              '${higher == 1 ? 'is' : 'are'} still out.',
      ],
    );
  }
}
