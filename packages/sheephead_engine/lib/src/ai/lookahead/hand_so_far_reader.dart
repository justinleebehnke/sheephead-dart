import '../../card.dart';
import '../../game_config.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../../relative_seat.dart';
import '../principles/card_values.interface.dart';
import 'hand_so_far.dto.dart';
import 'hand_so_far_reader.interface.dart';

class HandSoFarReader implements IHandSoFarReader {
  const HandSoFarReader(this._config, this._values);

  final GameConfig _config;
  final ICardValues _values;

  @override
  HandSoFarDto? read(PlayerViewDto view) {
    final phase = view.phase;
    if (phase is! TrickPlayPhaseViewDto || view.isLeaster) return null;
    final others = [
      for (final seat in RelativeSeat.values)
        ...view.opponents.where((o) => o.seat == seat),
    ];
    final players = [view.id, for (final o in others) o.id];
    final picker = view.isIPicker
        ? 0
        : 1 + others.indexWhere((o) => o.isPicker);
    final stealer = view.isIStealer
        ? 0
        : 1 + others.indexWhere((o) => o.isStealer);
    final isStolen = view.isIStealer || stealer > 0;
    if (!view.isIPicker && picker == 0) return null;

    final outOf = [for (final _ in players) <Suit>[]];
    final outOfTrump = [for (final _ in players) false];
    int? partnerCardSeat;
    final played = <Card>{};
    for (final trick in [
      for (final t in phase.history) t.plays,
      if (phase.trick.isNotEmpty) phase.trick,
    ]) {
      final lead = trick.first.card;
      for (final play in trick) {
        final seat = players.indexOf(play.playerId);
        played.add(play.card);
        if (play.card == _config.partnerCard) partnerCardSeat = seat;
        if (_values.isTrump(lead)) {
          if (!_values.isTrump(play.card)) outOfTrump[seat] = true;
        } else if (_values.isTrump(play.card) || play.card.suit != lead.suit) {
          if (!outOf[seat].contains(lead.suit)) outOf[seat].add(lead.suit);
        }
      }
    }
    final inThisTrick = {for (final p in phase.trick) p.playerId};
    final seen = {...view.hand, ...view.myBury, ...played};
    return HandSoFarDto(
      players: players,
      declarer: isStolen ? stealer : picker,
      picker: picker,
      isGoingAlone:
          view.isIGoingAlone || others.any((o) => o.isPicker && o.isGoingAlone),
      isStolen: isStolen,
      isPartnerCardBuried:
          view.isIPartnerCardBuried || others.any((o) => o.isPartnerCardBuried),
      isDoubles: view.isDoublesHand,
      hand: view.hand,
      legalCards: phase.legalCards,
      trick: phase.trick,
      history: phase.history,
      unseen: [
        for (final c in _config.deckComposition.cards)
          if (!seen.contains(c)) c,
      ],
      cardsHeld: [
        for (final (i, id) in players.indexed)
          i == 0
              ? 0
              : _config.handSize -
                    phase.history.length -
                    (inThisTrick.contains(id) ? 1 : 0),
      ],
      shownOutOf: outOf,
      shownOutOfTrump: outOfTrump,
      knownBury: view.myBury,
      partnerCardSeat: partnerCardSeat,
    );
  }
}
