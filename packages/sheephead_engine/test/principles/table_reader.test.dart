import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));

class _FakePartners implements IPartnerReader {
  _FakePartners(this.odds);
  final Map<PlayerId, int> odds;

  @override
  List<PartnerEstimateDto> estimate(PlayerViewDto view) => [
    for (final MapEntry(:key, :value) in odds.entries)
      PartnerEstimateDto(playerId: key, percent: value, evidence: const []),
  ];
}

TableReader _readerWith(Map<PlayerId, int> odds) =>
    TableReader(GameConfig.spitzer4(), _values, _FakePartners(odds));

PlayedCardDto _p(PlayerId id, String c) =>
    PlayedCardDto(playerId: id, card: card(c));

SeatedPlayer _seat(
  PlayerId id,
  RelativeSeat seat, {
  bool picker = false,
  bool alone = false,
  bool stealer = false,
}) => SeatedPlayer(
  id: id,
  seat: seat,
  isPassed: false,
  isDealer: false,
  isPicker: picker,
  isGoingAlone: alone,
  isStealer: stealer,
);

TableReadDto _read({
  String hand = '9S',
  String? legal,
  List<PlayedCardDto> trick = const [],
  List<TakenTrickDto> history = const [],
  PlayerId picker = _right,
  bool alone = false,
  bool isPartner = false,
  Map<PlayerId, int> odds = const {},
  String bury = '',
}) => _readerWith(odds).read(
  PlayerViewDto(
    id: _me,
    hand: cards(hand),
    isMyTurnToAct: true,
    isIPicker: picker == _me,
    isIGoingAlone: picker == _me && alone,
    isIPartner: isPartner,
    myBury: cards(bury),
    opponents: [
      _seat(_left, RelativeSeat.left, picker: picker == _left, alone: alone),
      _seat(
        _across,
        RelativeSeat.across,
        picker: picker == _across,
        alone: alone,
      ),
      _seat(_right, RelativeSeat.right, picker: picker == _right, alone: alone),
    ],
    phase: TrickPlayPhaseViewDto(
      trick: trick,
      legalCards: cards(legal ?? hand),
      history: history,
    ),
  ),
  TrickPlayPhaseViewDto(
    trick: trick,
    legalCards: cards(legal ?? hand),
    history: history,
  ),
);

TakenTrickDto _taken(List<PlayedCardDto> plays, PlayerId winner) =>
    TakenTrickDto(plays: plays, winnerId: winner, points: 0);

void main() {
  group('roles and friends', () {
    test('a defender counts everyone but the picker as a friend', () {
      // When
      final read = _read();

      // Then
      expect(read.role, PlayRole.defender);
      expect(read.friends, [_left, _across]);
    });

    test('once the J♦ shows, its player is no defender\'s friend', () {
      // When
      final read = _read(
        history: [
          _taken([
            _p(_left, 'JD'),
            _p(_across, '9D'),
            _p(_right, 'QC'),
            _p(_me, '8D'),
          ], _right),
        ],
      );

      // Then
      expect(read.friends, [_across]);
      expect(read.isPartnerRevealed, isTrue);
    });

    test('the partner\'s friend is the picker', () {
      // When
      final read = _read(isPartner: true);

      // Then
      expect(read.role, PlayRole.partner);
      expect(read.friends, [_right]);
    });

    test('the picker has no friend until the partner is revealed', () {
      // When
      final before = _read(picker: _me);
      final after = _read(
        picker: _me,
        history: [
          _taken([
            _p(_me, 'QC'),
            _p(_left, 'JD'),
            _p(_across, '9D'),
            _p(_right, '8D'),
          ], _me),
        ],
      );

      // Then
      expect(before.role, PlayRole.picker);
      expect(before.friends, isEmpty);
      expect(after.friends, [_left]);
    });

    test('a defender knows when the picker went alone', () {
      // When
      final read = _read(alone: true);

      // Then
      expect(read.isGoingAlone, isTrue);
      expect(_read().isGoingAlone, isFalse);
    });

    test('the picker trusts a player at 90% or more to be the partner', () {
      // When
      final read = _read(picker: _me, odds: {_left: 5, _across: 90, _right: 5});

      // Then
      expect(read.friends, [_across]);
    });

    test('the picker trusts nobody below 90%', () {
      // When
      final read = _read(picker: _me, odds: {_left: 9, _across: 89, _right: 2});

      // Then
      expect(read.friends, isEmpty);
    });

    test('judges who is the partner by its suspects\' odds, and passes the '
        'others on', () {
      // Given
      final reader = TableReader(
        GameConfig.spitzer4(),
        _values,
        _FakePartners({_left: 60, _across: 40}),
        suspects: _FakePartners({_left: 5, _across: 95}),
      );

      // When
      final read = reader.read(
        trickView(hand: 'AS 9S', picker: 3, trick: '9C AC KC'),
        trickView(hand: 'AS 9S', picker: 3, trick: '9C AC KC').phase
            as TrickPlayPhaseViewDto,
      );

      // Then
      expect(read.friends, [_left]);
      expect([for (final e in read.partnerEstimates) e.percent], [60, 40]);
    });

    test('a defender counts a player at 90% or more as no friend', () {
      // When
      final read = _read(odds: {_left: 3, _across: 92});

      // Then
      expect(read.friends, [_left]);
    });

    test(
      'against a lone picker, the J♦ player is still a defender\'s friend',
      () {
        // When: the picker chopped, and the player across played the J♦.
        final read = _read(
          alone: true,
          history: [
            _taken([
              _p(_left, '9D'),
              _p(_across, 'JD'),
              _p(_right, 'QC'),
              _p(_me, '8D'),
            ], _right),
          ],
        );

        // Then
        expect(read.isPartnerRevealed, isFalse);
        expect(read.friends, [_left, _across]);
      },
    );

    test('the read carries each player\'s odds of being the hidden '
        'partner', () {
      // When
      final read = _read(odds: {_left: 3, _across: 85});

      // Then
      expect(
        {for (final e in read.partnerEstimates) e.playerId.value: e.percent},
        {_left.value: 3, _across.value: 85},
      );
    });

    test('with no partner to hide, there are no odds', () {
      // When
      final read = _read(alone: true, odds: {_left: 3, _across: 85});

      // Then
      expect(read.partnerEstimates, isEmpty);
    });

    test('a lone picker has no friend even after the J♦ shows', () {
      // When
      final read = _read(
        picker: _me,
        alone: true,
        history: [
          _taken([
            _p(_me, 'QC'),
            _p(_left, 'JD'),
            _p(_across, '9D'),
            _p(_right, '8D'),
          ], _me),
        ],
      );

      // Then
      expect(read.isGoingAlone, isTrue);
      expect(read.friends, isEmpty);
    });
  });

  group('the trick', () {
    test('players after come in seat order, minus those who have played', () {
      // When
      final leading = _read();
      final third = _read(trick: [_p(_across, '9H'), _p(_right, 'KH')]);

      // Then
      expect(leading.playersAfter, [_left, _across, _right]);
      expect(third.playersAfter, [_left]);
    });

    test('knows when the picker plays last to the viewer\'s lead', () {
      // When
      final rightPicks = _read();
      final leftPicks = _read(picker: _left);

      // Then
      expect(rightPicks.isPickerLast, isTrue);
      expect(leftPicks.isPickerLast, isFalse);
    });

    test('finds the winning card, the points, and the cards that beat it', () {
      // When
      final read = _read(
        hand: 'AH 9H QS',
        legal: 'AH 9H',
        trick: [_p(_across, 'KH'), _p(_right, '10H')],
      );

      // Then
      expect(read.winning!.card, card('10H'));
      expect(read.trickPoints, 14);
      expect(read.winningCards, cards('AH'));
    });

    test('knows when no unseen card can beat the winner', () {
      // When
      final beatable = _read(trick: [_p(_right, '7D')]);
      final unbeatable = _read(
        trick: [_p(_right, '7D')],
        history: [
          _taken([
            _p(_me, 'QC'),
            _p(_left, '9D'),
            _p(_across, '8D'),
            _p(_right, 'JD'),
          ], _me),
        ],
      );

      // Then
      expect(beatable.isWinnerUnbeatable, isFalse);
      expect(unbeatable.isWinnerUnbeatable, isTrue);
    });
  });

  group('memory of the hand', () {
    final history = [
      _taken([
        _p(_left, 'QC'),
        _p(_across, '9D'),
        _p(_right, '8D'),
        _p(_me, 'JD'),
      ], _left),
      _taken([
        _p(_left, 'AS'),
        _p(_across, '9S'),
        _p(_right, 'QH'),
        _p(_me, 'KS'),
      ], _right),
    ];

    test('counts outstanding trump and spots the boss', () {
      // When
      final read = _read(hand: '7D QS AH', history: history);

      // Then
      expect(read.outstandingTrump, cards('QD JC JS JH AD 10D KD'));
      expect(read.bossTrump, card('7D'));
    });

    test('remembers the suits led and the picker\'s voids', () {
      // When
      final read = _read(history: history);

      // Then
      expect(read.ledSuits, [Suit.spades]);
      expect(read.pickerVoidSuits, [Suit.spades]);
    });
  });

  group('what friends threw', () {
    test('a defender remembers the fail suit a friend threw off', () {
      // Given: spades led; the across friend threw the K♥ (picker is right).
      final history = [
        _taken([
          _p(_left, 'AS'),
          _p(_across, 'KH'),
          _p(_right, 'QC'),
          _p(_me, '9S'),
        ], _right),
      ];

      // When
      final read = _read(hand: '10H 9C', history: history);

      // Then
      expect(read.friendThrowSuits, [Suit.hearts]);
    });

    test('a trump played on a fail lead is not a throw', () {
      final history = [
        _taken([
          _p(_left, 'AS'),
          _p(_across, 'JD'),
          _p(_right, '10S'),
          _p(_me, '9S'),
        ], _across),
      ];
      expect(_read(history: history).friendThrowSuits, isEmpty);
    });

    test('an enemy\'s throw is not counted', () {
      final history = [
        _taken([
          _p(_left, 'AS'),
          _p(_across, '10S'),
          _p(_right, 'KH'),
          _p(_me, '9S'),
        ], _left),
      ];
      expect(_read(history: history).friendThrowSuits, isEmpty);
    });
  });

  group('tricks taken', () {
    test('knows whether this player has taken a trick yet', () {
      // Given
      final mine = _taken([
        _p(_me, 'QC'),
        _p(_left, '9D'),
        _p(_across, '8D'),
        _p(_right, 'KD'),
      ], _me);
      final theirs = _taken([
        _p(_left, 'AS'),
        _p(_across, 'KS'),
        _p(_right, '9S'),
        _p(_me, '10S'),
      ], _left);

      // When
      final none = _read(history: [theirs]);
      final one = _read(history: [theirs, mine]);

      // Then
      expect(none.isTrickTaken, isFalse);
      expect(one.isTrickTaken, isTrue);
    });
  });

  group('points taken', () {
    // The left took 25 (a defender's friend); the right took 15 (the picker).
    final history = [
      _taken([
        _p(_left, 'AS'),
        _p(_across, '10S'),
        _p(_right, '9S'),
        _p(_me, 'KH'),
      ], _left),
      _taken([
        _p(_right, 'QC'),
        _p(_me, '10D'),
        _p(_left, '9D'),
        _p(_across, 'JC'),
      ], _right),
    ];

    test("a defender counts their side's points and the picker's", () {
      // When
      final read = _read(hand: 'AH 9H', history: history);

      // Then
      expect(read.sidePoints, 25);
      expect(read.enemyPoints, 15);
    });

    test('the picker counts their own bury for their side', () {
      // When
      final read = _read(
        hand: 'AH 9H',
        history: history,
        picker: _me,
        alone: true,
        bury: 'AC 10H',
      );

      // Then
      expect(read.sidePoints, 21);
      expect(read.enemyPoints, 40);
    });
  });

  group('counting trump', () {
    // Trump led; the left player threw a fail card: out of trump.
    final history = [
      _taken([
        _p(_across, 'QS'),
        _p(_right, 'JC'),
        _p(_me, '9D'),
        _p(_left, '9H'),
      ], _across),
    ];

    test('a player who did not follow a trump lead is out of trump', () {
      // When
      final read = _read(hand: 'AS KS', history: history);

      // Then
      expect(read.trumpVoids, [_left]);
    });

    test('knows when the picker is out of trump', () {
      // Given: trump led; the picker (right) threw a fail card.
      final pickerOut = [
        _taken([
          _p(_across, 'QS'),
          _p(_right, '9C'),
          _p(_me, '9D'),
          _p(_left, 'JH'),
        ], _across),
      ];

      // Then
      expect(_read(history: pickerOut).isPickerOutOfTrump, isTrue);
      expect(_read(history: history).isPickerOutOfTrump, isFalse);
    });

    test('knows when every enemy is out of trump', () {
      // Given: I am the picker; all three others showed out of trump.
      final allOut = [
        _taken([
          _p(_me, 'QS'),
          _p(_left, '9C'),
          _p(_across, '9H'),
          _p(_right, '9S'),
        ], _me),
      ];

      // Then
      expect(_read(history: allOut, picker: _me).areEnemiesOutOfTrump, isTrue);
      expect(
        _read(history: history, picker: _me).areEnemiesOutOfTrump,
        isFalse,
      );
    });

    test('a trump winner is safe when everyone still to play is out of '
        'trump', () {
      // Given: the left player (out of trump) is the only one still to play.
      final read = _read(
        hand: 'AS',
        legal: 'AS',
        history: history,
        trick: [_p(_across, 'AH'), _p(_right, 'QH')],
      );

      // Then
      expect(read.playersAfter, [_left]);
      expect(read.isWinnerSafe, isTrue);
    });

    test('a trump winner is not safe while someone behind may hold trump', () {
      final read = _read(
        hand: 'AS',
        legal: 'AS',
        trick: [_p(_across, 'AH'), _p(_right, 'QH')],
      );
      expect(read.isWinnerSafe, isFalse);
    });
  });
}
