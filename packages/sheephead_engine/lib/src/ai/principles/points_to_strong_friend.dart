import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_id.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'card_values.interface.dart';
import 'table_read.dto.dart';
import 'table_reader.interface.dart';

/// Trust a strong friend: a defender whose friend is winning with a queen
/// or better gives them an ace or ten, even with an enemy still to play who
/// might just beat it. Never to a player who may well be the hidden partner,
/// by the same measure as `SafeSchmear` (v24, 2026-12-31; see
/// `AI_PRINCIPLES.md`).
class PointsToStrongFriend implements IAdvisor {
  const PointsToStrongFriend(
    this._inner,
    this._reader,
    this._values, {
    this.partnerDoubtLimit = 70,
    this.likelierPartnerGap = 20,
  });

  /// The highest chance of being the hidden partner, in percent, a "friend"
  /// may have and still be given points.
  final int partnerDoubtLimit;

  /// How much likelier than the other player to be the hidden partner a
  /// "friend" must be to get no points.
  final int likelierPartnerGap;

  final IAdvisor _inner;
  final ITableReader _reader;
  final ICardValues _values;

  static const _richPoints = 10;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final advice = _inner.advise(view);
    final phase = view.phase;
    final chosen = advice?.command;
    if (advice == null ||
        chosen is! PlayCardCommandDto ||
        phase is! TrickPlayPhaseViewDto ||
        view.isLeaster) {
      return advice;
    }
    final read = _reader.read(view, phase);
    final rich = _richCard(read, chosen.card);
    if (rich == null || rich == chosen.card) return advice;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: rich),
      summary: 'Schmear the ${rich.label}',
      reasons: [
        'A friend\'s ${read.winning!.card.label} is winning, and few cards '
            'can beat a queen or better.',
        'It isn\'t certain, but it holds often enough: give your side the '
            '${_values.points(rich)} points of the ${rich.label}.',
      ],
    );
  }

  Card? _richCard(TableReadDto read, Card chosen) {
    final winning = read.winning;
    if (read.role != PlayRole.defender || winning == null) return null;
    if (!read.friends.contains(winning.playerId)) return null;
    if (!_isQueenOrBetter(winning.card)) return null;
    if (_mayBePartner(read, winning.playerId)) return null;
    if (read.winningCards.contains(chosen)) return null;
    final rich = [
      for (final c in read.legalCards)
        if (_values.points(c) >= _richPoints && !read.winningCards.contains(c))
          c,
    ];
    return rich.isEmpty ? null : _values.richest(rich);
  }

  bool _mayBePartner(TableReadDto read, PlayerId friend) {
    if (read.isPartnerRevealed) return false;
    final odds = read.partnerEstimates
        .where((e) => e.playerId == friend)
        .firstOrNull;
    return odds != null &&
        (odds.percent > partnerDoubtLimit ||
            read.partnerEstimates.any(
              (e) =>
                  e.playerId != friend &&
                  odds.percent - e.percent >= likelierPartnerGap,
            ));
  }

  /// The trump rank of the lowest queen.
  int get _lowestQueen => [
    for (final s in Suit.values) ?_values.trumpRank(Card(s, Rank.queen)),
  ].reduce((a, b) => a < b ? a : b);

  bool _isQueenOrBetter(Card c) {
    final r = _values.trumpRank(c);
    return r != null && r >= _lowestQueen;
  }
}
