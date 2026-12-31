import '../../card.dart';
import '../../card_play_rules.interface.dart';
import '../../command.dto.dart';
import '../../played_card.dto.dart';
import '../../taken_trick.dto.dart';
import '../../trick_play.dart';
import '../../trick_resolver.interface.dart';
import '../../trump_evaluator.interface.dart';
import '../advisor.interface.dart';
import 'hand_playout.interface.dart';
import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';
import 'imagined_view.interface.dart';

/// Plays a hand to its end, everyone taking the adviser's card on what they
/// alone could see.
class HandPlayout implements IHandPlayout {
  const HandPlayout(
    this._advisor,
    this._views,
    this._rules,
    this._resolver,
    this._trump,
  );

  final IAdvisor _advisor;
  final IImaginedView _views;
  final ICardPlayRules _rules;
  final ITrickResolver _resolver;
  final ITrumpEvaluator _trump;

  @override
  List<TakenTrickDto> play(HandSoFarDto so, ImaginedDealDto deal, Card card) {
    final hands = [
      for (final h in deal.hands) [...h],
    ];
    final tricks = [...so.history];
    var trick = [
      for (final p in so.trick)
        TrickPlay(playerIndex: so.players.indexOf(p.playerId), card: p.card),
    ];
    var seat = 0;
    var next = card;
    while (true) {
      hands[seat].remove(next);
      trick = [...trick, TrickPlay(playerIndex: seat, card: next)];
      if (trick.length == so.players.length) {
        seat = _resolver.winner(trick);
        tricks.add(
          TakenTrickDto(
            plays: _plays(so, trick),
            winnerId: so.players[seat],
            points: trick.fold(0, (sum, p) => sum + _trump.cardPoints(p.card)),
          ),
        );
        trick = const [];
        if (hands[seat].isEmpty) return tricks;
      } else {
        seat = (seat + 1) % so.players.length;
      }
      next = _choose(seat, so, deal, hands[seat], trick, tricks);
    }
  }

  Card _choose(
    int seat,
    HandSoFarDto so,
    ImaginedDealDto deal,
    List<Card> hand,
    List<TrickPlay> trick,
    List<TakenTrickDto> tricks,
  ) {
    final legal = _rules.legalCards(hand, trick);
    if (legal.length == 1) return legal.single;
    final command = _advisor
        .advise(
          _views.of(
            seat,
            so,
            deal,
            hand: [...hand],
            legalCards: legal,
            trick: _plays(so, trick),
            history: tricks,
          ),
        )
        ?.command;
    return command is PlayCardCommandDto ? command.card : legal.first;
  }

  List<PlayedCardDto> _plays(HandSoFarDto so, List<TrickPlay> trick) => [
    for (final p in trick)
      PlayedCardDto(playerId: so.players[p.playerIndex], card: p.card),
  ];
}
