import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'card_values.interface.dart';
import 'table_read.dto.dart';
import 'table_reader.interface.dart';

/// The picker second to a trick an enemy is winning, with 10 or more
/// points on it, takes it with their lowest queen (or better) rather than
/// the A♦ or 10♦: two players still to play could overtrump, and then the
/// diamond's points go with the trick. Found by counterfactual mining;
/// duels +0.26 to +0.33 a game against the AI opponents, no effect against
/// beginners (2026-12-09).
class PickerSecondQueen implements IAdvisor {
  const PickerSecondQueen(this._inner, this._reader, this._values);

  final IAdvisor _inner;
  final ITableReader _reader;
  final ICardValues _values;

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
    final queen = _queen(_reader.read(view, phase), chosen.card);
    if (queen == null) return advice;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: queen),
      summary: 'Take it with the ${queen.label}',
      reasons: [
        'Take these points, but not with the ${chosen.card.label}: two '
            'players still to play could overtrump it, and its own '
            '${_values.points(chosen.card)} points would go with the trick.',
        'The ${queen.label} is much harder to beat.',
      ],
    );
  }

  Card? _queen(TableReadDto read, Card chosen) {
    final winning = read.winning;
    if (read.role != PlayRole.picker || read.trick.length != 1) return null;
    if (winning == null || read.friends.contains(winning.playerId)) {
      return null;
    }
    if (read.trickPoints < 10) return null;
    final rank = _values.trumpRank(chosen);
    if (rank == null || _values.points(chosen) < 10) return null;
    if (!read.winningCards.contains(chosen)) return null;
    final queens = [
      for (final c in read.winningCards)
        if ((_values.trumpRank(c) ?? -1) >= _lowestQueen) c,
    ];
    return queens.isEmpty ? null : _values.weakest(queens);
  }

  /// The trump rank of the lowest trump queen.
  int get _lowestQueen => [
    for (final s in Suit.values) ?_values.trumpRank(Card(s, Rank.queen)),
  ].reduce((a, b) => a < b ? a : b);
}
