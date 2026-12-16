import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'card_values.interface.dart';
import 'table_read.dto.dart';
import 'table_reader.interface.dart';

/// Second hand low: a defender second to a trick an enemy is winning, with
/// under 10 points on it, doesn't spend a queen (or better) to take it:
/// two players still to play can overtrump, and there is little to win.
/// Plays the lowest low diamond instead (a trump below the jacks worth
/// under 10). Found by counterfactual mining; duels +0.48 to +0.54 a game
/// against every opponent type, beginners included (2026-12-09).
class SecondHandLow implements IAdvisor {
  const SecondHandLow(this._inner, this._reader, this._values);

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
    final low = _lowDiamond(read, chosen.card);
    if (low == null) return advice;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: low),
      summary: 'Play the ${low.label}',
      reasons: [
        'Second hand low: the ${chosen.card.label} is wasted here. The '
            'trick has no points to speak of, and two players still to play '
            'can overtrump it.',
        'Play the ${low.label} and save the ${chosen.card.label} for a '
            'trick worth winning.',
      ],
    );
  }

  Card? _lowDiamond(TableReadDto read, Card chosen) {
    final winning = read.winning;
    if (read.role != PlayRole.defender || read.trick.length != 1) return null;
    if (winning == null || read.friends.contains(winning.playerId)) {
      return null;
    }
    if (read.trickPoints >= 10) return null;
    if (!read.winningCards.contains(chosen) || !_isQueenOrBetter(chosen)) {
      return null;
    }
    final low = [
      for (final c in read.legalCards)
        if (_isLowDiamond(c)) c,
    ];
    return low.isEmpty ? null : _values.weakest(low);
  }

  int get _lowestQueen => _lowest(Rank.queen);
  int get _lowestJack => _lowest(Rank.jack);

  /// The trump rank of the lowest trump card of [rank].
  int _lowest(Rank rank) => [
    for (final s in Suit.values) ?_values.trumpRank(Card(s, rank)),
  ].reduce((a, b) => a < b ? a : b);

  bool _isQueenOrBetter(Card c) {
    final r = _values.trumpRank(c);
    return r != null && r >= _lowestQueen;
  }

  bool _isLowDiamond(Card c) {
    final r = _values.trumpRank(c);
    return r != null && r < _lowestJack && _values.points(c) < 10;
  }
}
