import 'package:sheephead_engine/sheephead_engine.dart';

import 'protocol_codec.interface.dart';
import 'table_seat.dto.dart';
import 'turn_clock.dto.dart';

/// Thrown internally when input does not have the expected shape; always
/// caught and turned into a null decode.
class _Malformed implements Exception {
  const _Malformed();
}

class ProtocolCodec implements IProtocolCodec {
  const ProtocolCodec();

  static const _ranks = {
    Rank.seven: '7',
    Rank.eight: '8',
    Rank.nine: '9',
    Rank.ten: '10',
    Rank.jack: 'J',
    Rank.queen: 'Q',
    Rank.king: 'K',
    Rank.ace: 'A',
  };
  static const _suits = {
    Suit.clubs: 'C',
    Suit.diamonds: 'D',
    Suit.hearts: 'H',
    Suit.spades: 'S',
  };

  // --- cards -------------------------------------------------------------

  @override
  String encodeCard(Card card) => '${_ranks[card.rank]}${_suits[card.suit]}';

  @override
  Card? decodeCard(Object? json) {
    if (json is! String || json.length < 2) return null;
    final rank = _keyFor(_ranks, json.substring(0, json.length - 1));
    final suit = _keyFor(_suits, json[json.length - 1]);
    if (rank == null || suit == null) return null;
    return Card(suit, rank);
  }

  // --- commands ----------------------------------------------------------

  @override
  Map<String, Object?> encodeCommand(CommandDto command) => switch (command) {
    PassCommandDto() => {'type': 'pass'},
    PickCommandDto() => {'type': 'pick'},
    BuryCommandDto c => {
      'type': 'bury',
      'cards': [for (final card in c.cards) encodeCard(card)],
      'chop': c.chop,
    },
    StealCommandDto() => {'type': 'steal'},
    DeclineStealCommandDto() => {'type': 'declineSteal'},
    PlayCardCommandDto c => {'type': 'playCard', 'card': encodeCard(c.card)},
  };

  @override
  CommandDto? decodeCommand(Object? json, PlayerId seat) => _read(() {
    final map = _map(json);
    return switch (map['type']) {
      'pass' => PassCommandDto(seat),
      'pick' => PickCommandDto(seat),
      'bury' => BuryCommandDto(
        playerId: seat,
        cards: _cards(map['cards']),
        chop: _bool(map['chop']),
      ),
      'steal' => StealCommandDto(seat),
      'declineSteal' => DeclineStealCommandDto(seat),
      'playCard' => PlayCardCommandDto(
        playerId: seat,
        card: _card(map['card']),
      ),
      _ => throw const _Malformed(),
    };
  });

  // --- results -----------------------------------------------------------

  @override
  Map<String, Object?> encodeResult(CommandResultDto result) =>
      switch (result) {
        Accepted() => {'type': 'accepted'},
        Rejected r => {'type': 'rejected', 'reason': r.reason},
      };

  @override
  CommandResultDto? decodeResult(Object? json) => _read(() {
    final map = _map(json);
    return switch (map['type']) {
      'accepted' => const Accepted(),
      'rejected' => Rejected(_string(map['reason'])),
      _ => throw const _Malformed(),
    };
  });

  // --- seats -------------------------------------------------------------

  @override
  List<Map<String, Object?>> encodeSeats(List<TableSeatDto> seats) => [
    for (final s in seats)
      {
        'seat': s.seat,
        'kind': s.kind.name,
        'name': s.name,
        'isConnected': s.isConnected,
        'isAutopilot': s.isAutopilot,
      },
  ];

  @override
  List<TableSeatDto>? decodeSeats(Object? json) => _read(
    () => [
      for (final entry in _list(json))
        TableSeatDto(
          seat: _int(_map(entry)['seat']),
          kind: _enum(TableSeatKind.values, _map(entry)['kind']),
          name: _string(_map(entry)['name']),
          isConnected: _bool(_map(entry)['isConnected']),
          // Absent from older servers: nobody on autopilot.
          isAutopilot: _map(entry)['isAutopilot'] == null
              ? false
              : _bool(_map(entry)['isAutopilot']),
        ),
    ],
  );

  @override
  Map<String, Object?>? encodeTurnClock(TurnClockDto? clock) => clock == null
      ? null
      : {
          'seat': clock.seat,
          'secondsLeft': clock.secondsLeft,
          'canExtend': clock.canExtend,
        };

  @override
  TurnClockDto? decodeTurnClock(Object? json) => json == null
      ? null
      : _read(() {
          final map = _map(json);
          return TurnClockDto(
            seat: _int(map['seat']),
            secondsLeft: _int(map['secondsLeft']),
            canExtend: _bool(map['canExtend']),
          );
        });

  // --- views -------------------------------------------------------------

  @override
  Map<String, Object?> encodeView(PlayerViewDto view) => {
    'id': view.id.value,
    'hand': _encodeCards(view.hand),
    'opponents': [for (final o in view.opponents) _encodeSeated(o)],
    'isMyTurnToAct': view.isMyTurnToAct,
    'phase': _encodePhase(view.phase),
    'isDoublesHand': view.isDoublesHand,
    'isCutCardDoubles': view.isCutCardDoubles,
    'queuedDoublesHands': view.queuedDoublesHands,
    'isLeaster': view.isLeaster,
    'isIDealer': view.isIDealer,
    'isIPicker': view.isIPicker,
    'isIGoingAlone': view.isIGoingAlone,
    'isIPartnerCardBuried': view.isIPartnerCardBuried,
    'isIPartner': view.isIPartner,
    'isIStealer': view.isIStealer,
    'isIRobbed': view.isIRobbed,
    'partnerEstimates': [
      for (final e in view.partnerEstimates)
        {'id': e.playerId.value, 'percent': e.percent, 'evidence': e.evidence},
    ],
    'standings': [for (final s in view.standings) _encodeScore(s)],
    'handsRemaining': view.handsRemaining,
    'sittingOutId': ?view.sittingOutId?.value,
    'isISittingOut': view.isISittingOut,
    'isCountingAidAllowed': view.isCountingAidAllowed,
    if (view.myBury.isNotEmpty) 'myBury': _encodeCards(view.myBury),
    'dealNumber': view.dealNumber,
    if (view.passOuts > 0) 'passOuts': view.passOuts,
    if (view.passedHands.isNotEmpty)
      'passedHands': [
        for (final p in view.passedHands)
          {
            'id': p.playerId.value,
            'seat': p.seat,
            'cards': _encodeCards(p.cards),
          },
      ],
    if (view.revealed case final r?)
      'revealed': {
        'hands': [
          for (final h in r.hands)
            {'id': h.playerId.value, 'cards': h.cards.map(encodeCard).toList()},
        ],
        'blind': r.blind.map(encodeCard).toList(),
        'buried': r.buried.map(encodeCard).toList(),
        'actingId': ?r.actingId?.value,
      },
  };

  @override
  PlayerViewDto? decodeView(Object? json) => _read(() {
    final map = _map(json);
    return PlayerViewDto(
      id: _player(map['id']),
      hand: _cards(map['hand']),
      opponents: [for (final o in _list(map['opponents'])) _decodeSeated(o)],
      isMyTurnToAct: _bool(map['isMyTurnToAct']),
      phase: _decodePhase(map['phase']),
      isDoublesHand: _bool(map['isDoublesHand']),
      isCutCardDoubles: _bool(map['isCutCardDoubles']),
      queuedDoublesHands: _int(map['queuedDoublesHands']),
      isLeaster: _bool(map['isLeaster']),
      isIDealer: _bool(map['isIDealer']),
      isIPicker: _bool(map['isIPicker']),
      isIGoingAlone: _bool(map['isIGoingAlone']),
      isIPartnerCardBuried: _bool(map['isIPartnerCardBuried']),
      isIPartner: _bool(map['isIPartner']),
      isIStealer: _bool(map['isIStealer']),
      isIRobbed: _bool(map['isIRobbed']),
      // Absent from older servers: no estimates.
      partnerEstimates: [
        for (final e
            in map['partnerEstimates'] == null
                ? const <Object?>[]
                : _list(map['partnerEstimates']))
          _decodeEstimate(e),
      ],
      // Absent from older servers: no game progress.
      standings: [
        for (final s
            in map['standings'] == null
                ? const <Object?>[]
                : _list(map['standings']))
          _decodeScore(s),
      ],
      handsRemaining: map['handsRemaining'] == null
          ? 0
          : _int(map['handsRemaining']),
      sittingOutId: map['sittingOutId'] == null
          ? null
          : _player(map['sittingOutId']),
      // Absent from older servers: everyone plays.
      isISittingOut: map['isISittingOut'] == null
          ? false
          : _bool(map['isISittingOut']),
      // Absent from older servers, which had no such setting: allowed.
      myBury: map['myBury'] == null ? const [] : _cards(map['myBury']),
      // Absent from older servers, and until there is something to tell.
      dealNumber: map['dealNumber'] == null ? 0 : _int(map['dealNumber']),
      passOuts: map['passOuts'] == null ? 0 : _int(map['passOuts']),
      passedHands: [
        for (final p
            in map['passedHands'] == null
                ? const <Object?>[]
                : _list(map['passedHands']))
          _decodePassedHand(p),
      ],
      isCountingAidAllowed: map['isCountingAidAllowed'] == null
          ? true
          : _bool(map['isCountingAidAllowed']),
      revealed: map['revealed'] == null
          ? null
          : _decodeRevealed(map['revealed']),
    );
  });

  PassedHandDto _decodePassedHand(Object? json) {
    final map = _map(json);
    return PassedHandDto(
      playerId: _player(map['id']),
      seat: _int(map['seat']),
      cards: _cards(map['cards']),
    );
  }

  RevealedCardsDto _decodeRevealed(Object? json) {
    final map = _map(json);
    return RevealedCardsDto(
      hands: [
        for (final h in _list(map['hands']))
          RevealedHandDto(
            playerId: _player(_map(h)['id']),
            cards: _cards(_map(h)['cards']),
          ),
      ],
      blind: _cards(map['blind']),
      buried: _cards(map['buried']),
      actingId: map['actingId'] == null ? null : _player(map['actingId']),
    );
  }

  PartnerEstimateDto _decodeEstimate(Object? json) {
    final map = _map(json);
    return PartnerEstimateDto(
      playerId: _player(map['id']),
      percent: _int(map['percent']),
      evidence: [for (final line in _list(map['evidence'])) _string(line)],
    );
  }

  Map<String, Object?> _encodeSeated(SeatedPlayer p) => {
    'id': p.id.value,
    'seat': p.seat.name,
    'isPassed': p.isPassed,
    'isDealer': p.isDealer,
    'isPicker': p.isPicker,
    'isGoingAlone': p.isGoingAlone,
    'isDeclinedSteal': p.isDeclinedSteal,
    'isStealer': p.isStealer,
    'isRobbed': p.isRobbed,
    'isPartner': p.isPartner,
    'isPartnerCardBuried': p.isPartnerCardBuried,
    'isHoldingPartnerCard': p.isHoldingPartnerCard,
    'cardPlayed': p.cardPlayed == null ? null : encodeCard(p.cardPlayed!),
    'isToAct': p.isToAct,
  };

  SeatedPlayer _decodeSeated(Object? json) {
    final map = _map(json);
    final cardPlayed = map['cardPlayed'];
    return SeatedPlayer(
      id: _player(map['id']),
      seat: _enum(RelativeSeat.values, map['seat']),
      isPassed: _bool(map['isPassed']),
      isDealer: _bool(map['isDealer']),
      isPicker: _bool(map['isPicker']),
      isGoingAlone: _bool(map['isGoingAlone']),
      isDeclinedSteal: _bool(map['isDeclinedSteal']),
      isStealer: _bool(map['isStealer']),
      isRobbed: _bool(map['isRobbed']),
      isPartner: _bool(map['isPartner']),
      isPartnerCardBuried: _bool(map['isPartnerCardBuried']),
      isHoldingPartnerCard: _bool(map['isHoldingPartnerCard']),
      cardPlayed: cardPlayed == null ? null : _card(cardPlayed),
      isToAct: _bool(map['isToAct']),
    );
  }

  Map<String, Object?> _encodePhase(PhaseViewDto phase) => switch (phase) {
    PickPhaseViewDto() => {'type': 'pick'},
    AllPassPhaseViewDto p => {
      'type': 'allPass',
      'isRedealDoubles': p.isRedealDoubles,
    },
    BuryPhaseViewDto p => {
      'type': 'bury',
      'isChopAllowed': p.isChopAllowed,
      'announcedBuryCards': _encodeCards(p.announcedBuryCards),
    },
    StealPhaseViewDto() => {'type': 'steal'},
    TrickPlayPhaseViewDto p => {
      'type': 'trickPlay',
      'leadSuit': p.leadSuit?.name,
      'trick': [for (final play in p.trick) _encodePlay(play)],
      'legalCards': _encodeCards(p.legalCards),
      'history': [
        for (final t in p.history)
          {
            'plays': [for (final play in t.plays) _encodePlay(play)],
            'winnerId': t.winnerId.value,
            'points': t.points,
          },
      ],
    },
    TrickResultPhaseViewDto p => {
      'type': 'trickResult',
      'cardPlayed': encodeCard(p.cardPlayed),
      'trickWinnerId': p.trickWinnerId.value,
      'layingDownId': ?p.layingDownId?.value,
    },
    HandResultPhaseViewDto p => {
      'type': 'handResult',
      'results': [for (final s in p.results) _encodeScore(s)],
      'pickingSideCardPoints': p.pickingSideCardPoints,
      'pickingSideTricks': p.pickingSideTricks.name,
      'isNoTrickPenalty': p.isNoTrickPenalty,
      'isTiedHand': p.isTiedHand,
    },
    LeasterResultPhaseViewDto p => {
      'type': 'leasterResult',
      'results': [for (final s in p.results) _encodeScore(s)],
      'blind': _encodeCards(p.blind),
      'winnerId': p.winnerId?.value,
    },
    GameResultPhaseViewDto p => {
      'type': 'gameResult',
      'standings': [for (final s in p.standings) _encodeScore(s)],
      'endedOnPassedOutHand': p.endedOnPassedOutHand,
    },
  };

  PhaseViewDto _decodePhase(Object? json) {
    final map = _map(json);
    return switch (map['type']) {
      'pick' => const PickPhaseViewDto(),
      'allPass' => AllPassPhaseViewDto(
        isRedealDoubles: _bool(map['isRedealDoubles']),
      ),
      'bury' => BuryPhaseViewDto(
        isChopAllowed: _bool(map['isChopAllowed']),
        announcedBuryCards: _cards(map['announcedBuryCards']),
      ),
      'steal' => const StealPhaseViewDto(),
      'trickPlay' => TrickPlayPhaseViewDto(
        leadSuit: map['leadSuit'] == null
            ? null
            : _enum(Suit.values, map['leadSuit']),
        trick: [for (final p in _list(map['trick'])) _decodePlay(p)],
        legalCards: _cards(map['legalCards']),
        history: [
          for (final t in _list(map['history']))
            TakenTrickDto(
              plays: [for (final p in _list(_map(t)['plays'])) _decodePlay(p)],
              winnerId: _player(_map(t)['winnerId']),
              points: _int(_map(t)['points']),
            ),
        ],
      ),
      'trickResult' => TrickResultPhaseViewDto(
        cardPlayed: _card(map['cardPlayed']),
        trickWinnerId: _player(map['trickWinnerId']),
        layingDownId: map['layingDownId'] == null
            ? null
            : _player(map['layingDownId']),
      ),
      'handResult' => HandResultPhaseViewDto(
        results: [for (final s in _list(map['results'])) _decodeScore(s)],
        pickingSideCardPoints: _int(map['pickingSideCardPoints']),
        // Older servers do not say: told by card points, as before.
        pickingSideTricks: map['pickingSideTricks'] == null
            ? TricksTaken.some
            : _enum(TricksTaken.values, map['pickingSideTricks']),
        isNoTrickPenalty: _bool(map['isNoTrickPenalty']),
        isTiedHand: _bool(map['isTiedHand']),
      ),
      'leasterResult' => LeasterResultPhaseViewDto(
        results: [for (final s in _list(map['results'])) _decodeScore(s)],
        blind: _cards(map['blind']),
        winnerId: map['winnerId'] == null ? null : _player(map['winnerId']),
      ),
      'gameResult' => GameResultPhaseViewDto(
        standings: [for (final s in _list(map['standings'])) _decodeScore(s)],
        endedOnPassedOutHand: _bool(map['endedOnPassedOutHand']),
      ),
      _ => throw const _Malformed(),
    };
  }

  Map<String, Object?> _encodePlay(PlayedCardDto play) => {
    'playerId': play.playerId.value,
    'card': encodeCard(play.card),
  };

  PlayedCardDto _decodePlay(Object? json) {
    final map = _map(json);
    return PlayedCardDto(
      playerId: _player(map['playerId']),
      card: _card(map['card']),
    );
  }

  Map<String, Object?> _encodeScore(PlayerScore score) => {
    'id': score.id.value,
    'handPoints': score.handPoints,
    'runningTotal': score.runningTotal,
  };

  PlayerScore _decodeScore(Object? json) {
    final map = _map(json);
    return PlayerScore(
      id: _player(map['id']),
      handPoints: _int(map['handPoints']),
      runningTotal: _int(map['runningTotal']),
    );
  }

  // --- strict readers ----------------------------------------------------

  T? _read<T>(T Function() decode) {
    try {
      return decode();
    } on _Malformed {
      return null;
    }
  }

  List<String> _encodeCards(List<Card> cards) => [
    for (final card in cards) encodeCard(card),
  ];

  Map<String, Object?> _map(Object? json) =>
      json is Map<String, Object?> ? json : throw const _Malformed();

  List<Object?> _list(Object? json) =>
      json is List<Object?> ? json : throw const _Malformed();

  bool _bool(Object? json) => json is bool ? json : throw const _Malformed();

  int _int(Object? json) => json is int ? json : throw const _Malformed();

  String _string(Object? json) =>
      json is String ? json : throw const _Malformed();

  PlayerId _player(Object? json) => PlayerId(_int(json));

  Card _card(Object? json) => decodeCard(json) ?? (throw const _Malformed());

  List<Card> _cards(Object? json) => [for (final c in _list(json)) _card(c)];

  T _enum<T extends Enum>(List<T> values, Object? json) =>
      values.where((v) => v.name == json).firstOrNull ??
      (throw const _Malformed());

  K? _keyFor<K>(Map<K, String> map, String value) {
    for (final entry in map.entries) {
      if (entry.value == value) return entry.key;
    }
    return null;
  }
}
