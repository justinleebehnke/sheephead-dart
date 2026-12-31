import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_names.interface.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A picker who can't win a trick gives their points to the player who is
/// probably their partner, once nobody left to play can take it.
class SchmearToLikelyPartner implements IPlayPrinciple {
  const SchmearToLikelyPartner(this._values, this._names, {this.minOdds = 60});

  final ICardValues _values;
  final ICardNames _names;

  /// The chance of being the partner, in percent, that is a reasonable guess.
  final int minOdds;

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (read.role != PlayRole.picker || winning == null) return null;
    if (read.isPartnerRevealed || read.winningCards.isNotEmpty) return null;
    final isSure =
        read.playersAfter.isEmpty ||
        read.isWinnerUnbeatable ||
        read.isWinnerSafe;
    final isLikely = read.partnerEstimates.any(
      (e) => e.playerId == winning.playerId && e.percent >= minOdds,
    );
    if (!isSure || !isLikely) return null;
    final given = [
      for (final c in read.legalCards)
        if (!_isQueenOrBetter(c)) c,
    ];
    if (given.isEmpty) return null;
    final card = _values.richest(given);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Schmear ${_names.name(card, read.legalCards)}',
      reasons: [
        'The ${winning.card.label} has this trick for sure, and whoever '
            'played it is probably your partner.',
        'You can\'t win it yourself, so give it your points: the '
            '${card.label} adds ${_values.points(card)}.',
        ?_names.sameNote(card, read.legalCards),
      ],
    );
  }

  bool _isQueenOrBetter(Card c) {
    final rank = _values.trumpRank(c);
    final queen = _values.trumpRank(const Card(Suit.diamonds, Rank.queen));
    return rank != null && queen != null && rank >= queen;
  }
}
