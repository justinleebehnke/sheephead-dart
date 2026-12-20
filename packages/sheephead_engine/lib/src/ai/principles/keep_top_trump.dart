import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'card_values.interface.dart';
import 'table_read.dto.dart';
import 'table_reader.interface.dart';

/// Keep your top trump: a trick your side already has for sure doesn't need
/// a queen (or the Q♣ or 7♦) schmeared onto it for a point or two. Give
/// the richest card below the queens instead and keep the queen to win a
/// trick later. Applies to the defenders and the picker's partner, not the
/// picker. Found from a player's report; duels +0.27 to +0.54 a game
/// against every opponent type (v17, 2026-12-19).
class KeepTopTrump implements IAdvisor {
  const KeepTopTrump(this._inner, this._reader, this._values);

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
    final read = _reader.read(view, phase);
    final lower = _lowerCard(read, chosen.card);
    if (lower == null) return advice;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: lower),
      summary: 'Play the ${lower.label}',
      reasons: [
        'The trick is already your side\'s: nobody still to play can take '
            'it.',
        'Keep your ${chosen.card.label}: it can still win a trick later, '
            'which is worth far more than its ${_values.points(chosen.card)} '
            'points now. Give the ${lower.label} instead.',
      ],
    );
  }

  Card? _lowerCard(TableReadDto read, Card chosen) {
    final winning = read.winning;
    if (read.role == PlayRole.picker || winning == null) return null;
    if (!read.friends.contains(winning.playerId) || !read.isWinnerSafe) {
      return null;
    }
    if (!_isQueenOrBetter(chosen)) return null;
    final lower = [
      for (final c in read.legalCards)
        if (!_isQueenOrBetter(c)) c,
    ];
    return lower.isEmpty ? null : _values.richest(lower);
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
