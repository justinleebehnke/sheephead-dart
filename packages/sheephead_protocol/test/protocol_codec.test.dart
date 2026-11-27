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
      const HandResultPhaseViewDto(
        results: [
          PlayerScore(id: PlayerId(1), handPoints: -3, runningTotal: 4),
        ],
        pickingSideCardPoints: 61,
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
      expect(decoded.opponents.last.isToAct, isTrue);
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
}
