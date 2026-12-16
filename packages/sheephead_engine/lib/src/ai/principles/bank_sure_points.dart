import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';
import 'card_values.interface.dart';

/// Playing last with a card that wins, win with the richest winning card
/// (never a queen, jack or the 7♦, which win tricks later): the trick
/// can't be lost, so bank its points. (Points-target read; duels +0.69 and
/// +0.53 a game against v13, 2026-12-08.)
class BankSurePoints implements IAdvisor {
  const BankSurePoints(this._inner, this._values);

  final IAdvisor _inner;
  final ICardValues _values;

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final advice = _inner.advise(view);
    final phase = view.phase;
    if (advice == null || phase is! TrickPlayPhaseViewDto) return advice;
    final chosen = advice.command;
    if (chosen is! PlayCardCommandDto || phase.trick.length != 3) {
      return advice;
    }
    final lead = phase.trick.first.card;
    var winning = lead;
    for (final p in phase.trick.skip(1)) {
      if (_values.beats(p.card, winning, lead)) winning = p.card;
    }
    if (!_values.beats(chosen.card, winning, lead)) return advice;
    final rich = [
      for (final c in phase.legalCards)
        if (!_isPower(c) && _values.beats(c, winning, lead)) c,
    ];
    if (rich.isEmpty) return advice;
    final card = _values.richest(rich);
    if (_values.points(card) <= _values.points(chosen.card)) return advice;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: card),
      summary: 'Take it with the ${card.label}',
      reasons: [
        'You play last and can win this trick, so it is yours for sure.',
        'Win it with the ${card.label} and bank its ${_values.points(card)} '
            'points; keep your queens, jacks and the 7♦ for tricks that '
            'are still in doubt.',
      ],
    );
  }

  bool _isPower(Card c) =>
      _values.isTrump(c) &&
      (c.rank == Rank.queen || c.rank == Rank.jack || c.rank == Rank.seven);
}
