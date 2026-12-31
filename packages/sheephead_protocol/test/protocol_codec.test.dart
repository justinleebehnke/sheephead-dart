import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

const codec = ProtocolCodec();
const qc = Card(Suit.clubs, Rank.queen);
const tenH = Card(Suit.hearts, Rank.ten);
const seven = Card(Suit.diamonds, Rank.seven);

/// Encodes, sends through real JSON text, and decodes again.
PlayerViewDto roundTrip(PlayerViewDto view) => codec.decodeView(
  jsonDecode(jsonEncode(codec.encodeView(view))) as Map<String, Object?>,
)!;

String wire(PlayerViewDto view) => jsonEncode(codec.encodeView(view));

PlayerViewDto viewIn(PhaseViewDto phase) => PlayerViewDto(
  id: const PlayerId(2),
  hand: const [qc, tenH],
  opponents: const [
    SeatedPlayer(
      id: PlayerId(3),
      seat: RelativeSeat.left,
      isPassed: true,
      isDealer: false,
      isPicker: false,
      isGoingAlone: false,
      cardPlayed: seven,
    ),
    SeatedPlayer(
      id: PlayerId(0),
      seat: RelativeSeat.across,
      isPassed: false,
      isDealer: true,
      isPicker: true,
      isGoingAlone: true,
      isDeclinedSteal: true,
      isStealer: true,
      isRobbed: true,
      isPartner: true,
      isPartnerCardBuried: true,
      isHoldingPartnerCard: true,
      isToAct: true,
    ),
  ],
  isMyTurnToAct: true,
  phase: phase,
  isDoublesHand: true,
  isCutCardDoubles: true,
  queuedDoublesHands: 3,
  isLeaster: true,
  isIDealer: true,
  isIPicker: true,
  isIGoingAlone: true,
  isIPartner: true,
  isIStealer: true,
  isIRobbed: true,
  partnerEstimates: const [
    PartnerEstimateDto(
      playerId: PlayerId(3),
      percent: 80,
      evidence: ['Led trump in trick 1.'],
    ),
  ],
  standings: const [
    PlayerScore(id: PlayerId(0), handPoints: 2, runningTotal: -7),
  ],
  handsRemaining: 9,
);

void main() {
  group('cards', () {
    test('are written as rank then suit letter', () {
      expect(codec.encodeCard(qc), 'QC');
      expect(codec.encodeCard(tenH), '10H');
      expect(codec.encodeCard(seven), '7D');
    });

    test('every card reads back as itself', () {
      for (final card in DeckComposition.full().cards) {
        expect(codec.decodeCard(codec.encodeCard(card)), card);
      }
    });

    test('anything else is not a card', () {
      for (final text in [null, 3, '', 'Q', 'QX', '1C', 'qc']) {
        expect(codec.decodeCard(text), isNull, reason: '$text');
      }
    });
  });

  group('commands', () {
    const seat = PlayerId(2);

    CommandDto? read(Map<String, Object?> json) =>
        codec.decodeCommand(jsonDecode(jsonEncode(json)) as Object?, seat);

    test('every command round-trips, the seat supplied by the server', () {
      final commands = <CommandDto>[
        const PassCommandDto(PlayerId(9)),
        const PickCommandDto(PlayerId(9)),
        const BuryCommandDto(
          playerId: PlayerId(9),
          cards: [qc, tenH],
          chop: true,
        ),
        const StealCommandDto(PlayerId(9)),
        const DeclineStealCommandDto(PlayerId(9)),
        const PlayCardCommandDto(playerId: PlayerId(9), card: seven),
      ];
      for (final command in commands) {
        final decoded = read(codec.encodeCommand(command))!;
        expect(decoded.runtimeType, command.runtimeType);
        expect(codec.encodeCommand(decoded), codec.encodeCommand(command));
      }
    });

    test('the wire never carries a player; the seat always wins', () {
      final json = codec.encodeCommand(const PickCommandDto(PlayerId(1)));
      expect(json.containsKey('playerId'), isFalse);

      final decoded = read({'type': 'pick', 'playerId': 1});
      expect((decoded! as PickCommandDto).playerId, seat);
    });

    test('a bury reads its cards and chop', () {
      final bury =
          read({
                'type': 'bury',
                'cards': ['QC', '10H'],
                'chop': true,
              })!
              as BuryCommandDto;
      expect(bury.cards, [qc, tenH]);
      expect(bury.chop, isTrue);
      expect(bury.playerId, seat);
    });

    test('malformed commands read as nothing', () {
      final bad = <Object?>[
        null,
        'pick',
        <String, Object?>{},
        {'type': 'dance'},
        {'type': 'playCard'},
        {'type': 'playCard', 'card': 'ZZ'},
        {'type': 'bury', 'cards': 'QC'},
        {
          'type': 'bury',
          'cards': ['QC', 7],
          'chop': false,
        },
        {
          'type': 'bury',
          'cards': ['QC'],
        },
      ];
      for (final json in bad) {
        expect(codec.decodeCommand(json, seat), isNull, reason: '$json');
      }
    });
  });

  group('results', () {
    test('accepted and rejected round-trip', () {
      expect(
        codec.decodeResult(codec.encodeResult(const Accepted())),
        isA<Accepted>(),
      );
      final rejected = codec.decodeResult(
        codec.encodeResult(const Rejected('Must follow suit')),
      );
      expect((rejected! as Rejected).reason, 'Must follow suit');
    });

    test('anything else reads as nothing', () {
      expect(codec.decodeResult({'type': 'maybe'}), isNull);
      expect(codec.decodeResult({'type': 'rejected'}), isNull);
    });
  });

  group('views', () {
    final phases = <PhaseViewDto>[
      const PickPhaseViewDto(),
      const AllPassPhaseViewDto(),
      const AllPassPhaseViewDto(isRedealDoubles: false),
      const BuryPhaseViewDto(isChopAllowed: true, announcedBuryCards: [qc]),
      const StealPhaseViewDto(),
      const TrickPlayPhaseViewDto(),
      const TrickPlayPhaseViewDto(
        leadSuit: Suit.hearts,
        trick: [PlayedCardDto(playerId: PlayerId(1), card: tenH)],
        legalCards: [tenH],
        history: [
          TakenTrickDto(
            plays: [PlayedCardDto(playerId: PlayerId(0), card: qc)],
            winnerId: PlayerId(0),
            points: 3,
          ),
        ],
      ),
      const TrickResultPhaseViewDto(cardPlayed: qc, trickWinnerId: PlayerId(3)),
      const TrickResultPhaseViewDto(
        cardPlayed: qc,
        trickWinnerId: PlayerId(3),
        layingDownId: PlayerId(1),
      ),
      const HandResultPhaseViewDto(
        results: [
          PlayerScore(id: PlayerId(1), handPoints: -3, runningTotal: 4),
        ],
        pickingSideCardPoints: 61,
        pickingSideTricks: TricksTaken.all,
        isNoTrickPenalty: true,
        isTiedHand: true,
      ),
      const LeasterResultPhaseViewDto(
        results: [PlayerScore(id: PlayerId(1), handPoints: 3, runningTotal: 3)],
        blind: [qc, tenH],
        winnerId: PlayerId(1),
      ),
      const LeasterResultPhaseViewDto(results: [], blind: []),
      const GameResultPhaseViewDto(
        standings: [
          PlayerScore(id: PlayerId(0), handPoints: 0, runningTotal: -2),
        ],
        endedOnPassedOutHand: true,
      ),
    ];

    for (final phase in phases) {
      test('a view in ${phase.runtimeType} survives the wire unchanged', () {
        final view = viewIn(phase);
        final decoded = roundTrip(view);
        expect(decoded.phase.runtimeType, phase.runtimeType);
        expect(wire(decoded), wire(view));
      });
    }

    test('a trick result names who laid down, or nobody', () {
      PlayerId? layingDown(TrickResultPhaseViewDto phase) =>
          (roundTrip(viewIn(phase)).phase as TrickResultPhaseViewDto)
              .layingDownId;

      expect(
        layingDown(
          const TrickResultPhaseViewDto(
            cardPlayed: qc,
            trickWinnerId: PlayerId(3),
            layingDownId: PlayerId(1),
          ),
        ),
        const PlayerId(1),
      );
      expect(
        layingDown(
          const TrickResultPhaseViewDto(
            cardPlayed: qc,
            trickWinnerId: PlayerId(3),
          ),
        ),
        isNull,
      );
    });

    test('every field of the view itself is carried', () {
      final decoded = roundTrip(viewIn(const PickPhaseViewDto()));
      expect(decoded.id, const PlayerId(2));
      expect(decoded.hand, [qc, tenH]);
      expect(decoded.isMyTurnToAct, isTrue);
      expect(decoded.isDoublesHand, isTrue);
      expect(decoded.isCutCardDoubles, isTrue);
      expect(decoded.queuedDoublesHands, 3);
      expect(decoded.isLeaster, isTrue);
      expect(decoded.isIStealer, isTrue);
      final opponent = decoded.opponents.first;
      expect(opponent.seat, RelativeSeat.left);
      expect(opponent.isPassed, isTrue);
      expect(opponent.cardPlayed, seven);
      expect(decoded.opponents.last.cardPlayed, isNull);
      expect(decoded.opponents.last.isPartnerCardBuried, isTrue);
      expect(decoded.opponents.last.isHoldingPartnerCard, isTrue);
      expect(decoded.opponents.last.isToAct, isTrue);
      final estimate = decoded.partnerEstimates.single;
      expect(estimate.playerId, const PlayerId(3));
      expect(estimate.percent, 80);
      expect(estimate.evidence, ['Led trump in trick 1.']);
      expect(decoded.standings.single.runningTotal, -7);
      expect(decoded.handsRemaining, 9);
    });

    test('a spectator\'s view carries every card, face up', () {
      final base = viewIn(const PickPhaseViewDto());
      final watched = PlayerViewDto(
        id: base.id,
        hand: base.hand,
        opponents: base.opponents,
        isMyTurnToAct: false,
        phase: base.phase,
        revealed: const RevealedCardsDto(
          hands: [
            RevealedHandDto(playerId: PlayerId(1), cards: [qc, tenH]),
          ],
          blind: [tenH],
          buried: [qc],
          actingId: PlayerId(1),
        ),
      );

      final revealed = roundTrip(watched).revealed!;

      expect(revealed.hands.single.playerId, const PlayerId(1));
      expect(revealed.hands.single.cards, [qc, tenH]);
      expect(revealed.blind, [tenH]);
      expect(revealed.buried, [qc]);
      expect(revealed.actingId, const PlayerId(1));
    });

    test('who deals and sits out survives the wire', () {
      final base = viewIn(const PickPhaseViewDto());
      final sitting = PlayerViewDto(
        id: base.id,
        hand: base.hand,
        opponents: base.opponents,
        isMyTurnToAct: false,
        phase: base.phase,
        sittingOutId: const PlayerId(4),
        isISittingOut: true,
      );

      final decoded = roundTrip(sitting);

      expect(decoded.sittingOutId, const PlayerId(4));
      expect(decoded.isISittingOut, isTrue);
      expect(roundTrip(base).sittingOutId, isNull);
      expect(roundTrip(base).isISittingOut, isFalse);
    });

    test('whether counting aids are allowed survives the wire', () {
      final base = viewIn(const PickPhaseViewDto());
      final allowed = PlayerViewDto(
        id: base.id,
        hand: base.hand,
        opponents: base.opponents,
        isMyTurnToAct: false,
        phase: base.phase,
        isCountingAidAllowed: true,
      );
      expect(roundTrip(allowed).isCountingAidAllowed, isTrue);
      expect(roundTrip(base).isCountingAidAllowed, isFalse);
    });

    test('the picker\'s own bury survives the wire', () {
      final base = viewIn(const PickPhaseViewDto());
      final picker = PlayerViewDto(
        id: base.id,
        hand: base.hand,
        opponents: base.opponents,
        isMyTurnToAct: false,
        phase: base.phase,
        myBury: const [Card(Suit.clubs, Rank.ace), Card(Suit.spades, Rank.ten)],
      );
      expect(roundTrip(picker).myBury, picker.myBury);
      expect(roundTrip(base).myBury, isEmpty);
    });

    test('the hands passed so far survive the wire', () {
      final base = viewIn(const PickPhaseViewDto());
      final later = PlayerViewDto(
        id: base.id,
        hand: base.hand,
        opponents: base.opponents,
        isMyTurnToAct: false,
        phase: base.phase,
        passOuts: 2,
        passedHands: const [
          PassedHandDto(
            playerId: PlayerId(3),
            seat: 1,
            cards: [Card(Suit.clubs, Rank.queen), Card(Suit.spades, Rank.ten)],
          ),
        ],
      );
      final read = roundTrip(later);
      expect(read.passOuts, 2);
      expect(read.passedHands.single.playerId, const PlayerId(3));
      expect(read.passedHands.single.seat, 1);
      expect(read.passedHands.single.cards, later.passedHands.single.cards);
    });

    test('a view from a server that remembers no passed hands has none', () {
      final read = roundTrip(viewIn(const PickPhaseViewDto()));
      expect(read.passOuts, 0);
      expect(read.passedHands, isEmpty);
    });

    test('a player\'s view carries nothing revealed', () {
      expect(roundTrip(viewIn(const PickPhaseViewDto())).revealed, isNull);
    });

    test('a picker\'s own announced J♦ bury crosses the wire', () {
      // Given
      final view = PlayerViewDto(
        id: const PlayerId(0),
        hand: const [],
        opponents: const [],
        isMyTurnToAct: false,
        phase: const PickPhaseViewDto(),
        isIPartnerCardBuried: true,
      );

      // When
      final decoded = roundTrip(view);

      // Then
      expect(decoded.isIPartnerCardBuried, isTrue);
    });

    test('a view from an older server, without estimates, has none', () {
      final old = codec.encodeView(viewIn(const PickPhaseViewDto()))
        ..remove('partnerEstimates');
      expect(codec.decodeView(old)!.partnerEstimates, isEmpty);
    });

    test('a view from an older server, without game progress, has none', () {
      final old = codec.encodeView(viewIn(const PickPhaseViewDto()))
        ..remove('standings')
        ..remove('handsRemaining');
      final decoded = codec.decodeView(old)!;
      expect(decoded.standings, isEmpty);
      expect(decoded.handsRemaining, 0);
    });

    test('a malformed view reads as nothing', () {
      final good = codec.encodeView(viewIn(const PickPhaseViewDto()));
      expect(codec.decodeView({...good, 'hand': 'QC'}), isNull);
      expect(
        codec.decodeView({
          ...good,
          'phase': {'type': 'nap'},
        }),
        isNull,
      );
      expect(codec.decodeView({...good, 'id': null}), isNull);
    });
  });

  group('seats', () {
    test('a seat list survives the wire unchanged', () {
      // Given
      const seats = [
        TableSeatDto(
          seat: 0,
          kind: TableSeatKind.human,
          name: 'Bob',
          isConnected: false,
        ),
        TableSeatDto(
          seat: 1,
          kind: TableSeatKind.open,
          name: '',
          isConnected: false,
        ),
        TableSeatDto(
          seat: 2,
          kind: TableSeatKind.ai,
          name: 'rules',
          isConnected: true,
        ),
      ];

      // When
      final decoded = codec.decodeSeats(codec.encodeSeats(seats))!;

      // Then
      expect(decoded.map((s) => s.seat), [0, 1, 2]);
      expect(decoded.map((s) => s.kind), [
        TableSeatKind.human,
        TableSeatKind.open,
        TableSeatKind.ai,
      ]);
      expect(decoded.first.name, 'Bob');
      expect(decoded.map((s) => s.isConnected), [false, false, true]);
    });

    test('a seat the computer is playing for its player says so', () {
      // Given
      const seats = [
        TableSeatDto(
          seat: 0,
          kind: TableSeatKind.human,
          name: 'Bob',
          isConnected: true,
          isAutopilot: true,
        ),
      ];

      // When
      final decoded = codec.decodeSeats(codec.encodeSeats(seats))!;

      // Then
      expect(decoded.single.isAutopilot, isTrue);
    });

    test('a seat list from an older server has nobody on autopilot', () {
      final decoded = codec.decodeSeats([
        {'seat': 0, 'kind': 'human', 'name': 'Bob', 'isConnected': true},
      ])!;
      expect(decoded.single.isAutopilot, isFalse);
    });

    test('a malformed seat list decodes to null', () {
      expect(codec.decodeSeats('nope'), isNull);
      expect(
        codec.decodeSeats([
          {'seat': 0, 'kind': 'robot', 'name': '', 'isConnected': true},
        ]),
        isNull,
      );
    });
  });

  group('turn clock', () {
    test('a timed turn survives the wire', () {
      // Given
      const clock = TurnClockDto(seat: 2, secondsLeft: 12, canExtend: false);

      // When
      final decoded = codec.decodeTurnClock(codec.encodeTurnClock(clock))!;

      // Then
      expect(decoded.seat, 2);
      expect(decoded.secondsLeft, 12);
      expect(decoded.canExtend, isFalse);
    });

    test('no timed turn is carried as nothing', () {
      expect(codec.decodeTurnClock(codec.encodeTurnClock(null)), isNull);
    });
  });
}
