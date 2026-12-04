import '../../card.dart';
import '../../command.dto.dart';
import '../../phase_view.dto.dart';
import '../../player_id.dart';
import '../../player_view.dto.dart';
import '../../seated_player.dart';
import '../../trump_evaluator.interface.dart';
import '../advice.dto.dart';
import '../advisor.interface.dart';

/// "Make them pay for it": about to trump a fail trick with a low diamond
/// while a player still to play has shown out of that suit, trump with the
/// weakest jack or better instead, so an overtrump costs them a queen. Only
/// where the threat is known: applied to every trump, it lost points.
class MakeThemPay implements IAdvisor {
  const MakeThemPay(this._inner, this._trump);

  final IAdvisor _inner;
  final ITrumpEvaluator _trump;

  static const _lowestJack = Card(Suit.diamonds, Rank.jack);

  @override
  AdviceDto? advise(PlayerViewDto view) {
    final advice = _inner.advise(view);
    final phase = view.phase;
    if (advice == null || phase is! TrickPlayPhaseViewDto) return advice;
    final chosen = advice.command;
    final suit = phase.leadSuit;
    if (chosen is! PlayCardCommandDto || suit == null) return advice;
    if (phase.trick.any((p) => _trump.isTrump(p.card))) return advice;
    final jack = _trump.trumpRank(_lowestJack)!;
    if ((_trump.trumpRank(chosen.card) ?? jack) >= jack) return advice;
    final shownOut = _shownOutBehind(view, phase, suit);
    if (shownOut == null) return advice;
    final high = [
      for (final c in phase.legalCards)
        if ((_trump.trumpRank(c) ?? -1) >= jack) c,
    ];
    if (high.isEmpty) return advice;
    high.sort((a, b) => _trump.trumpRank(a)!.compareTo(_trump.trumpRank(b)!));
    final card = high.first;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: card),
      summary: 'Make them pay: trump with the ${card.label}',
      reasons: [
        'The player on your ${shownOut.seat.name} showed out of '
            '${suit.name} earlier, so they can trump this trick after you.',
        'Make them pay for it: trump with the ${card.label}, not the '
            '${chosen.card.label}, so overtrumping costs them a queen or '
            'better.',
      ],
    );
  }

  /// A player still to play this trick who failed to follow [suit] on an
  /// earlier trick.
  SeatedPlayer? _shownOutBehind(
    PlayerViewDto view,
    TrickPlayPhaseViewDto phase,
    Suit suit,
  ) {
    bool follows(Card c) => !_trump.isTrump(c) && c.suit == suit;
    final played = <PlayerId>{for (final p in phase.trick) p.playerId};
    for (final o in view.opponents) {
      if (played.contains(o.id)) continue;
      for (final trick in phase.history) {
        if (!follows(trick.plays.first.card)) continue;
        if (trick.plays.any((p) => p.playerId == o.id && !follows(p.card))) {
          return o;
        }
      }
    }
    return null;
  }
}
