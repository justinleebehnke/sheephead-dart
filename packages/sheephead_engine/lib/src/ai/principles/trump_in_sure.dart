import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'card_values.interface.dart';
import 'table_read.dto.dart';
import 'table_reader.interface.dart';

/// Trump in for sure: when trumping a friend's fail card to keep it from an
/// enemy still to play, use the lowest trump that no trump still out can
/// beat, if you hold one, rather than one the enemy could over-trump.
/// Applies to the defenders and the picker's partner, not the picker.
/// Found by the look-ahead study; duels +0.30 to +0.36 a game against
/// v17 (v18, 2026-12-19).
class TrumpInSure implements IAdvisor {
  const TrumpInSure(this._inner, this._reader, this._values);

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
    final sure = _sureTrump(read, chosen.card);
    if (sure == null) return advice;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: sure),
      summary: 'Trump in with the ${sure.label}',
      reasons: [
        'A friend\'s ${read.winning!.card.label} is winning, but an enemy '
            'still plays after you and could trump it.',
        'Trump in with the ${sure.label}: no trump still out can beat it, '
            'so the trick and its ${read.trickPoints} points are your '
            'side\'s for sure. The ${chosen.card.label} could be over-trumped.',
      ],
    );
  }

  Card? _sureTrump(TableReadDto read, Card chosen) {
    final winning = read.winning;
    if (read.role == PlayRole.picker || winning == null) return null;
    if (!read.friends.contains(winning.playerId)) return null;
    if (read.playersAfter.every(read.friends.contains)) return null;
    if (!_values.isTrump(chosen) || _values.isTrump(winning.card)) return null;
    final out = read.outstandingTrump;
    if (out.isEmpty) return null;
    final top = _values.trumpRank(out.first)!;
    if (_values.trumpRank(chosen)! > top) return null;
    final sure = [
      for (final c in read.legalCards)
        if (_values.isTrump(c) && _values.trumpRank(c)! > top) c,
    ];
    return sure.isEmpty ? null : _values.weakest(sure);
  }
}
