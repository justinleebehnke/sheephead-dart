import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _analyst = PlayAnalyst(TrickResolver(_trump), _trump);

SeatedPlayer _seat(
  int id, {
  bool isPicker = false,
  bool isPartner = false,
  bool isStealer = false,
}) => SeatedPlayer(
  id: PlayerId(id),
  seat: RelativeSeat.left,
  isPassed: false,
  isDealer: false,
  isPicker: isPicker,
  isGoingAlone: false,
  isPartner: isPartner,
  isStealer: isStealer,
);

/// Seat 0 is the viewer; [trick] is "seat:card" pairs in the order played.
PlaySituationDto _situation({
  List<String> trick = const [],
  String hand = 'QC AC 9C',
  String? legal,
  List<SeatedPlayer>? opponents,
  bool isIPicker = false,
  bool isIPartner = false,
  bool isIStealer = false,
  bool isLeaster = false,
}) {
  final phase = TrickPlayPhaseViewDto(
    trick: [
      for (final entry in trick)
        PlayedCardDto(
          playerId: PlayerId(int.parse(entry.split(':').first)),
          card: card(entry.split(':').last),
        ),
    ],
    legalCards: cards(legal ?? hand),
  );
  return _analyst.analyze(
    PlayerViewDto(
      id: const PlayerId(0),
      hand: cards(hand),
      opponents: opponents ?? [_seat(1, isPicker: true), _seat(2), _seat(3)],
      isMyTurnToAct: true,
      phase: phase,
      isIPicker: isIPicker,
      isIPartner: isIPartner,
      isIStealer: isIStealer,
      isLeaster: isLeaster,
    ),
    phase,
  );
}

void main() {
  group('position in the trick', () {
    test('an empty table means leading', () {
      final situation = _situation();
      expect(situation.isLeading, isTrue);
      expect(situation.isLastToPlay, isFalse);
      expect(situation.winningCards, isEmpty);
      expect(situation.isTeammateWinning, isFalse);
      expect(situation.trickPoints, 0);
    });

    test('with one card down the player neither leads nor plays last', () {
      final situation = _situation(trick: ['1:KC']);
      expect(situation.isLeading, isFalse);
      expect(situation.isLastToPlay, isFalse);
    });

    test('with everyone else down the player plays last', () {
      final situation = _situation(trick: ['1:KC', '2:10C', '3:9S']);
      expect(situation.isLastToPlay, isTrue);
    });

    test('the hand and legal cards are carried through', () {
      final situation = _situation(trick: ['1:KC'], legal: 'AC 9C');
      expect(situation.hand, cards('QC AC 9C'));
      expect(situation.legalCards, cards('AC 9C'));
    });
  });

  group('the trick so far', () {
    test('adds up the points on the table', () {
      expect(_situation(trick: ['1:KC', '2:10C', '3:QS']).trickPoints, 17);
    });

    test('lists the legal cards that would take it', () {
      final situation = _situation(trick: ['1:KC', '2:10C'], legal: 'AC 9C');
      expect(situation.winningCards, cards('AC'));
    });

    test('measures against the best card, not the last one', () {
      final situation = _situation(trick: ['1:QS', '2:8D'], hand: 'QH 7D');
      expect(situation.winningCards, cards('7D'));
    });

    test('an off-suit fail card never wins', () {
      final situation = _situation(trick: ['1:KC'], hand: 'AS');
      expect(situation.winningCards, isEmpty);
    });
  });

  group('which side the player is on', () {
    test('a plain defender is not on the picking side', () {
      expect(_situation().isOnPickingSide, isFalse);
    });

    test('the picker is', () {
      expect(_situation(isIPicker: true).isOnPickingSide, isTrue);
    });

    test('the partner is', () {
      expect(_situation(isIPartner: true).isOnPickingSide, isTrue);
    });

    test('the stealer is', () {
      expect(_situation(isIStealer: true).isOnPickingSide, isTrue);
    });

    test('a robbed picker is not', () {
      final situation = _situation(
        isIPicker: true,
        opponents: [_seat(1, isStealer: true), _seat(2), _seat(3)],
      );
      expect(situation.isOnPickingSide, isFalse);
    });

    test('a former partner is not once the blind is stolen', () {
      final situation = _situation(
        isIPartner: true,
        opponents: [_seat(1, isStealer: true), _seat(2), _seat(3)],
      );
      expect(situation.isOnPickingSide, isFalse);
    });
  });

  group('whether a teammate is winning', () {
    test('a defender counts another non-picker as a teammate', () {
      expect(_situation(trick: ['1:KC', '2:AC']).isTeammateWinning, isTrue);
    });

    test('in a Leaster nobody is a teammate', () {
      final situation = _situation(
        trick: ['2:AC'],
        opponents: [_seat(1), _seat(2), _seat(3)],
        isLeaster: true,
      );
      expect(situation.isTeammateWinning, isFalse);
    });

    test('a defender does not count the picker', () {
      expect(_situation(trick: ['1:AC', '2:KC']).isTeammateWinning, isFalse);
    });

    test('a defender does not count a revealed partner', () {
      final situation = _situation(
        trick: ['2:AC'],
        opponents: [
          _seat(1, isPicker: true),
          _seat(2, isPartner: true),
          _seat(3),
        ],
      );
      expect(situation.isTeammateWinning, isFalse);
    });

    test('the picker counts only a revealed partner', () {
      final opponents = [_seat(1), _seat(2, isPartner: true), _seat(3)];
      expect(
        _situation(
          trick: ['2:AC'],
          isIPicker: true,
          opponents: opponents,
        ).isTeammateWinning,
        isTrue,
      );
      expect(
        _situation(
          trick: ['3:AC'],
          isIPicker: true,
          opponents: opponents,
        ).isTeammateWinning,
        isFalse,
      );
    });

    test('the partner counts the picker and nobody else', () {
      expect(
        _situation(trick: ['1:AC'], isIPartner: true).isTeammateWinning,
        isTrue,
      );
      expect(
        _situation(trick: ['2:AC'], isIPartner: true).isTeammateWinning,
        isFalse,
      );
    });

    test('a stealer has no teammates', () {
      final situation = _situation(trick: ['2:AC'], isIStealer: true);
      expect(situation.isTeammateWinning, isFalse);
    });

    test('against a stealer, everyone else is a teammate — even the '
        'picker', () {
      final opponents = [
        _seat(1, isPicker: true),
        _seat(2, isStealer: true),
        _seat(3),
      ];
      expect(
        _situation(trick: ['1:AC'], opponents: opponents).isTeammateWinning,
        isTrue,
      );
      expect(
        _situation(trick: ['2:AC'], opponents: opponents).isTeammateWinning,
        isFalse,
      );
    });
  });
}
