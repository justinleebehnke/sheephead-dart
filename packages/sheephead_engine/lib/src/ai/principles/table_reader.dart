import '../../partner_estimate.dto.dart';
import '../../card.dart';
import '../../game_config.dart';
import '../../phase_view.dto.dart';
import '../../player_id.dart';
import '../../played_card.dto.dart';
import '../../player_view.dto.dart';
import '../../relative_seat.dart';
import 'card_values.interface.dart';
import 'partner_reader.interface.dart';
import 'table_read.dto.dart';
import 'table_reader.interface.dart';

/// Reads a trick-play view the way a player who remembers every card would.
class TableReader implements ITableReader {
  const TableReader(
    this._config,
    this._values,
    this._partners, {
    this.partnerOddsToTrust = 90,
    this.suspects,
  });

  final GameConfig _config;
  final ICardValues _values;
  final IPartnerReader _partners;

  /// A player whose chance of being the hidden partner (see
  /// [IPartnerReader]) reaches this percentage is treated as the partner.
  /// Chosen by simulation: trusting weaker reads cost points.
  final int partnerOddsToTrust;

  /// Whose odds [partnerOddsToTrust] is judged by, when it is not the odds in
  /// [TableReadDto.partnerEstimates]. The odds that predict people best are
  /// not the ones that make the AI's own play strongest (2026-12-30; see
  /// `AI_PRINCIPLES.md`).
  final IPartnerReader? suspects;

  @override
  TableReadDto read(PlayerViewDto view, TrickPlayPhaseViewDto phase) {
    final me = view.id;
    final stealer = view.isIStealer
        ? me
        : view.opponents.where((o) => o.isStealer).firstOrNull?.id;
    final picker = view.isIPicker
        ? me
        : view.opponents.where((o) => o.isPicker).firstOrNull?.id;
    final declarer = stealer ?? picker;
    final isGoingAlone =
        stealer != null ||
        view.isIGoingAlone ||
        view.opponents.any((o) => o.isPicker && o.isGoingAlone);

    final plays = [
      for (final taken in phase.history) ...taken.plays,
      ...phase.trick,
    ];
    final played = {for (final p in plays) p.card};
    // Against a lone picker (chop, steal), the J♦ is just a defender's card.
    final revealedPartner = isGoingAlone
        ? null
        : plays
              .where((p) => p.card == _config.partnerCard)
              .firstOrNull
              ?.playerId;

    final role = me == declarer
        ? PlayRole.picker
        : view.isIPartner
        ? PlayRole.partner
        : PlayRole.defender;
    final others = [for (final o in view.opponents) o.id];
    final estimates = isGoingAlone || revealedPartner != null
        ? const <PartnerEstimateDto>[]
        : _partners.estimate(view);
    final judged = suspects == null || estimates.isEmpty
        ? estimates
        : suspects!.estimate(view);
    final suspected = judged
        .where((e) => e.percent >= partnerOddsToTrust)
        .firstOrNull
        ?.playerId;
    final partnerGuess =
        revealedPartner ??
        switch (role) {
          PlayRole.partner => null,
          _ => suspected,
        };
    final friends = switch (role) {
      PlayRole.picker => [
        if (!isGoingAlone && partnerGuess != null) partnerGuess,
      ],
      PlayRole.partner => [?declarer],
      PlayRole.defender => [
        for (final id in others)
          if (id != declarer && id != partnerGuess) id,
      ],
    };

    // Seats in playing order after the viewer: left, across, right.
    final order = [
      for (final seat in RelativeSeat.values)
        for (final o in view.opponents)
          if (o.seat == seat) o.id,
    ];
    final toPlay = _config.playerCount - 1 - phase.trick.length;
    final playersAfter = order.take(toPlay).toList();

    final outstanding = [
      for (final c in _config.trumpOrder)
        if (!played.contains(c) && !view.hand.contains(c)) c,
    ];
    final unplayed = _config.trumpOrder.where((c) => !played.contains(c));
    final top = unplayed.firstOrNull;
    final boss = top != null && view.hand.contains(top) ? top : null;

    final ledSuits = <Suit>[];
    final pickerVoid = <Suit>[];
    for (final trick in [
      for (final taken in phase.history) taken.plays,
      phase.trick,
    ]) {
      if (trick.isEmpty) continue;
      final lead = trick.first.card;
      if (_values.isTrump(lead)) continue;
      if (!identical(trick, phase.trick) && !ledSuits.contains(lead.suit)) {
        ledSuits.add(lead.suit);
      }
      for (final p in trick) {
        final showsOut = _values.isTrump(p.card) || p.card.suit != lead.suit;
        if (p.playerId == declarer && showsOut) {
          if (!pickerVoid.contains(lead.suit)) pickerVoid.add(lead.suit);
        }
      }
    }

    PlayedCardDto? winning;
    for (final p in phase.trick) {
      if (winning == null ||
          _values.beats(p.card, winning.card, phase.trick.first.card)) {
        winning = p;
      }
    }
    final lead = phase.trick.firstOrNull?.card;
    final winningCards = winning == null
        ? <Card>[]
        : [
            for (final c in phase.legalCards)
              if (_values.beats(c, winning.card, lead!)) c,
          ];
    final unseen = [
      for (final c in _config.deckComposition.cards)
        if (!played.contains(c) && !view.hand.contains(c)) c,
    ];
    final isUnbeatable =
        winning != null &&
        !unseen.any((c) => _values.beats(c, winning!.card, lead!));

    // Counting trump: whoever failed to follow a trump lead has none left.
    final trumpVoids = <PlayerId>[];
    for (final trick in [
      for (final taken in phase.history) taken.plays,
      phase.trick,
    ]) {
      if (trick.isEmpty || !_values.isTrump(trick.first.card)) continue;
      for (final p in trick) {
        if (!_values.isTrump(p.card) && !trumpVoids.contains(p.playerId)) {
          trumpVoids.add(p.playerId);
        }
      }
    }
    final isWinnerSafe =
        isUnbeatable ||
        (winning != null &&
            _values.isTrump(winning.card) &&
            playersAfter.every(trumpVoids.contains));

    final friendThrows = <Suit>[];
    for (final taken in phase.history) {
      final lead = taken.plays.first.card;
      if (_values.isTrump(lead)) continue;
      for (final p in taken.plays) {
        final isThrow = !_values.isTrump(p.card) && p.card.suit != lead.suit;
        if (isThrow &&
            friends.contains(p.playerId) &&
            !friendThrows.contains(p.card.suit)) {
          friendThrows.add(p.card.suit);
        }
      }
    }

    return TableReadDto(
      playerId: me,
      hand: view.hand,
      legalCards: phase.legalCards,
      trick: phase.trick,
      isLeaster: view.isLeaster,
      role: role,
      isGoingAlone: isGoingAlone,
      isPartnerRevealed: revealedPartner != null,
      friends: friends,
      partnerEstimates: estimates,
      playersAfter: playersAfter,
      isPickerLast:
          phase.trick.isEmpty && declarer != null && order.last == declarer,
      outstandingTrump: outstanding,
      bossTrump: boss,
      ledSuits: ledSuits,
      pickerVoidSuits: pickerVoid,
      winning: winning,
      trickPoints: phase.trick.fold(
        0,
        (sum, p) => sum + _values.points(p.card),
      ),
      winningCards: winningCards,
      isWinnerUnbeatable: isUnbeatable,
      friendThrowSuits: friendThrows,
      trumpVoids: trumpVoids,
      isWinnerSafe: isWinnerSafe,
      isPickerOutOfTrump: declarer != null && trumpVoids.contains(declarer),
      areEnemiesOutOfTrump: [
        for (final id in others)
          if (!friends.contains(id)) id,
      ].every(trumpVoids.contains),
      isTrickTaken: phase.history.any((t) => t.winnerId == view.id),
      sidePoints:
          view.myBury.fold(0, (s, c) => s + _values.points(c)) +
          _pointsTaken(phase, (id) => id == view.id || friends.contains(id)),
      enemyPoints: _pointsTaken(
        phase,
        (id) => id != view.id && !friends.contains(id),
      ),
    );
  }

  /// Card points in the tricks won by players [isCounted] picks.
  int _pointsTaken(
    TrickPlayPhaseViewDto phase,
    bool Function(PlayerId) isCounted,
  ) => [
    for (final t in phase.history)
      if (isCounted(t.winnerId))
        for (final p in t.plays) _values.points(p.card),
  ].fold(0, (s, n) => s + n);
}
