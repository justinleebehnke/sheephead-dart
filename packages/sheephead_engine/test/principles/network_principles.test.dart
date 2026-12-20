import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));

PlayedCardDto _p(PlayerId id, String c) =>
    PlayedCardDto(playerId: id, card: card(c));

/// A read with sensible defaults: a defender leading a 2v2 hand.
TableReadDto _read({
  String hand = '',
  String? legal,
  List<PlayedCardDto> trick = const [],
  bool isLeaster = false,
  PlayRole role = PlayRole.defender,
  bool isGoingAlone = false,
  bool isPartnerRevealed = false,
  List<PlayerId> friends = const [],
  List<PlayerId>? playersAfter,
  bool isPickerLast = false,
  String outstanding = 'QC 7D QS QH QD JC JS JH JD AD 10D KD 9D 8D',
  String? boss,
  List<Suit> ledSuits = const [],
  bool isWinnerUnbeatable = false,
  List<Suit> pickerVoid = const [],
  List<Suit> friendThrows = const [],
  List<PlayerId> trumpVoids = const [],
  bool isWinnerSafe = false,
  bool isPickerOutOfTrump = false,
  bool areEnemiesOutOfTrump = false,
}) {
  final legalCards = cards(legal ?? hand);
  PlayedCardDto? winning;
  for (final p in trick) {
    if (winning == null ||
        _values.beats(p.card, winning.card, trick.first.card)) {
      winning = p;
    }
  }
  return TableReadDto(
    playerId: _me,
    hand: cards(hand),
    legalCards: legalCards,
    trick: trick,
    isLeaster: isLeaster,
    role: role,
    isGoingAlone: isGoingAlone,
    isPartnerRevealed: isPartnerRevealed,
    friends: friends,
    playersAfter:
        playersAfter ?? [_left, _across, _right].skip(trick.length).toList(),
    isPickerLast: isPickerLast,
    outstandingTrump: cards(outstanding),
    bossTrump: boss == null ? null : card(boss),
    ledSuits: ledSuits,
    pickerVoidSuits: pickerVoid,
    friendThrowSuits: friendThrows,
    trumpVoids: trumpVoids,
    isWinnerSafe: isWinnerSafe,
    isPickerOutOfTrump: isPickerOutOfTrump,
    areEnemiesOutOfTrump: areEnemiesOutOfTrump,
    winning: winning,
    trickPoints: trick.fold(0, (s, p) => s + _values.points(p.card)),
    winningCards: winning == null
        ? const []
        : [
            for (final c in legalCards)
              if (_values.beats(c, winning.card, trick.first.card)) c,
          ],
    isWinnerUnbeatable: isWinnerUnbeatable,
  );
}

Card? _played(AdviceDto? advice) => switch (advice?.command) {
  PlayCardCommandDto(:final card) => card,
  _ => null,
};

void main() {
  group('ShedFewestTrumpPoints', () {
    const principle = ShedFewestTrumpPoints(_values);

    test('following trump it cannot win, gives away the fewest points, even '
        'with a higher trump', () {
      // Given
      final read = _read(hand: 'AD JS', trick: [_p(_right, 'QC')]);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('JS'));
      expect(advice!.reasons.join(' '), contains('A♦'));
    });

    test('never gives up a queen to save points: only jacks and lower', () {
      // Given: the Q♠ is cheaper in points than the A♦, but a top trump.
      final read = _read(hand: 'QS AD', trick: [_p(_right, 'QC')]);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('AD'));
    });

    test('with equal points, keeps the higher trump', () {
      expect(
        _played(
          principle.advise(_read(hand: 'JS JD', trick: [_p(_right, 'QC')])),
        ),
        card('JD'),
      );
    });

    test('says nothing when a fail card can be played', () {
      expect(
        principle.advise(_read(hand: 'AD AS', trick: [_p(_right, 'QC')])),
        isNull,
      );
    });
  });

  group('PickerLeadsJack', () {
    const principle = PickerLeadsJack(_values);

    test('with the boss trump still out, leads a jack, not a queen', () {
      // Given
      final read = _read(hand: 'QS JH JC 9D', role: PlayRole.picker);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('JH'));
      expect(advice!.reasons.join(' '), contains('Q♠'));
    });

    test('switched to lowest trump, leads it even holding a jack', () {
      expect(
        _played(
          const PickerLeadsJack(
            _values,
            isLowestTrumpLed: true,
          ).advise(_read(hand: 'QS JH 8D 9D', role: PlayRole.picker)),
        ),
        card('8D'),
      );
    });

    test('a picker holding the J♦ keeps it hidden, leading another jack', () {
      expect(
        _played(
          PickerLeadsJack(
            _values,
            keptPartnerCard: card('JD'),
          ).advise(_read(hand: 'QS JH JD 9D', role: PlayRole.picker)),
        ),
        card('JH'),
      );
    });

    test('with the J♦ its only jack, leads its lowest other trump', () {
      final advice = PickerLeadsJack(
        _values,
        keptPartnerCard: card('JD'),
      ).advise(_read(hand: 'QS JD 9D 8D', role: PlayRole.picker));
      expect(_played(advice), card('8D'));
      expect(advice!.reasons.join(' '), contains('J♦ hidden'));
    });

    test('a lone picker has no secret to keep: the J♦ is just a jack', () {
      expect(
        _played(
          PickerLeadsJack(_values, keptPartnerCard: card('JD')).advise(
            _read(
              hand: 'QS JH JD 9D',
              role: PlayRole.picker,
              isGoingAlone: true,
            ),
          ),
        ),
        card('JD'),
      );
    });

    test('with no jack, leads its lowest trump', () {
      expect(
        _played(
          principle.advise(_read(hand: 'QS QH 9D 8D', role: PlayRole.picker)),
        ),
        card('8D'),
      );
    });

    test('holding the boss trump, leaves the lead to the boss principles', () {
      expect(
        principle.advise(
          _read(hand: 'QC JH 9D', role: PlayRole.picker, boss: 'QC'),
        ),
        isNull,
      );
    });

    test('only for the picker, on lead, with two trump or more', () {
      expect(principle.advise(_read(hand: 'QS JH 9D')), isNull);
      expect(
        principle.advise(
          _read(
            hand: 'QS JH',
            role: PlayRole.picker,
            trick: [_p(_right, 'AS')],
          ),
        ),
        isNull,
      );
      expect(
        principle.advise(_read(hand: 'JH AS', role: PlayRole.picker)),
        isNull,
      );
    });
  });

  group('PickerTrumpsWithJack', () {
    const principle = PickerTrumpsWithJack(_values);

    test(
      'trumping a fail lead, uses a jack rather than a rich low diamond',
      () {
        // Given
        final read = _read(
          hand: 'AD JS QS',
          role: PlayRole.picker,
          trick: [_p(_right, 'KH')],
        );

        // When
        final advice = principle.advise(read);

        // Then
        expect(_played(advice), card('JS'));
        expect(advice!.reasons.join(' '), contains('A♦'));
      },
    );

    test('leaves it to win-cheaply when the cheapest winner is no richer', () {
      expect(
        principle.advise(
          _read(
            hand: '9D JS',
            role: PlayRole.picker,
            trick: [_p(_right, 'KH')],
          ),
        ),
        isNull,
      );
    });

    test('late in the hand, with few trump out, says nothing', () {
      expect(
        principle.advise(
          _read(
            hand: 'AD JS',
            role: PlayRole.picker,
            trick: [_p(_right, 'KH')],
            outstanding: 'QC 7D 9D',
          ),
        ),
        isNull,
      );
    });

    test('only for the picker, on a fail lead', () {
      expect(
        principle.advise(_read(hand: 'AD JS', trick: [_p(_right, 'KH')])),
        isNull,
      );
      expect(
        principle.advise(
          _read(
            hand: 'AD JS',
            role: PlayRole.picker,
            trick: [_p(_right, 'QH')],
          ),
        ),
        isNull,
      );
    });
  });

  group('TrumpInForFriend', () {
    const principle = TrumpInForFriend(_values);

    test('a friend\'s fail card is winning with an enemy behind: trump in '
        'with a jack', () {
      // Given
      final read = _read(
        hand: 'AD JS QS',
        trick: [_p(_right, 'KH')],
        friends: [_right],
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('JS'));
      expect(advice!.summary, contains('Trump in'));
    });

    test('when a higher trump is still out, it does not promise to keep the '
        'trick', () {
      // Given
      final read = _read(
        hand: 'JC 8D AH',
        trick: [_p(_right, 'AS')],
        friends: [_right],
        outstanding: 'QS QD KD',
      );

      // When
      final advice = principle.advise(read);

      // Then
      final reasons = advice!.reasons.join(' ');
      expect(reasons, isNot(contains('keeps the trick')));
      expect(reasons, contains('2 trump that beat it are still out'));
    });

    test('when no trump still out beats it, it says the trick is kept', () {
      // Given
      final read = _read(
        hand: 'JC 8D AH',
        trick: [_p(_right, 'AS')],
        friends: [_right],
        outstanding: 'KD 9D',
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(advice!.reasons.join(' '), contains('keeps the trick'));
    });

    test('with no jack, trumps in with its lowest trump', () {
      expect(
        _played(
          principle.advise(
            _read(hand: '9D QS', trick: [_p(_right, 'KH')], friends: [_right]),
          ),
        ),
        card('9D'),
      );
    });

    test('says nothing when no enemy plays after', () {
      expect(
        principle.advise(
          _read(
            hand: 'AD JS',
            trick: [_p(_left, '9H'), _p(_across, '10H'), _p(_right, 'KH')],
            friends: [_across],
            playersAfter: const [],
          ),
        ),
        isNull,
      );
    });

    test('says nothing when it can follow suit, or the friend is trumping', () {
      expect(
        principle.advise(
          _read(
            hand: '9H JS',
            legal: '9H',
            trick: [_p(_right, 'KH')],
            friends: [_right],
          ),
        ),
        isNull,
      );
      expect(
        principle.advise(
          _read(
            hand: 'AD JS',
            trick: [_p(_left, 'KH'), _p(_across, 'QD')],
            friends: [_across],
          ),
        ),
        isNull,
      );
    });
  });

  group('tutor candidates, round 2', () {
    test('keep a stopper: throw from the suit the picker is out of', () {
      // Given: hearts is the only suit the picker could still hold.
      final read = _read(
        hand: '9H 8H KC',
        legal: '9H 8H KC',
        trick: [_p(_left, 'QH'), _p(_across, 'KD')],
        pickerVoid: const [Suit.clubs, Suit.spades],
      );

      // When
      final advice = ThrowCheapest(
        _values,
        CardNames(_values),
        isStopperKept: true,
      ).advise(read);

      // Then
      expect(_played(advice), card('KC'));
      expect(advice!.reasons.join(' '), contains('stopper'));
    });

    test('keep a stopper, but not at too high a price', () {
      final read = _read(
        hand: '9H AC',
        legal: '9H AC',
        trick: [_p(_left, 'QH'), _p(_across, 'KD')],
        pickerVoid: const [Suit.clubs],
      );
      expect(
        _played(
          ThrowCheapest(
            _values,
            CardNames(_values),
            isStopperKept: true,
          ).advise(read),
        ),
        card('9H'),
      );
    });

    test('picker leads a loser while few trump are out', () {
      final advice = const PickerLeadsLoser(_values).advise(
        _read(hand: 'QH 7S KH', role: PlayRole.picker, outstanding: 'QC JD 9D'),
      );
      expect(_played(advice), card('7S'));
      expect(advice!.reasons.join(' '), contains('Only 3 trump'));
    });

    test('a defender\'s low trump lead is explained as a cheap way to make '
        'the picker spend a trump, not as pulling every trump', () {
      // Given
      final read = _read(hand: 'AH JC 8D', outstanding: 'QS QD KD');

      // When
      final advice = const DefenderLeadsLateTrump(_values).advise(read);

      // Then
      final reasons = advice!.reasons.join(' ');
      expect(reasons, isNot(contains('pull them')));
      expect(reasons, contains('gives away no points'));
      expect(reasons, contains('the picker'));
    });

    test('picker keeps drawing trump while many are out', () {
      expect(
        const PickerLeadsLoser(
          _values,
        ).advise(_read(hand: 'QH 7S', role: PlayRole.picker)),
        isNull,
      );
    });

    test('a defender leads the suit a friend threw', () {
      final advice = const LeadFriendsThrow(
        _values,
      ).advise(_read(hand: '10C KS 9H', friendThrows: const [Suit.clubs]));
      expect(_played(advice), card('10C'));
      expect(advice!.summary, 'Lead the 10♣');
      expect(advice.reasons.join(' '), contains('short in clubs'));
    });

    test('nothing to lead when it holds none of the thrown suit', () {
      expect(
        const LeadFriendsThrow(
          _values,
        ).advise(_read(hand: 'KS 9H', friendThrows: const [Suit.clubs])),
        isNull,
      );
    });

    test('a defender trumping with an enemy behind uses a jack, not a low '
        'diamond', () {
      final advice = const DefenderTrumpsHigh(
        _values,
      ).advise(_read(hand: '9D JS QS', trick: [_p(_right, 'AH')]));
      expect(_played(advice), card('JS'));
      expect(advice!.reasons.join(' '), contains('rather than the 9♦'));
    });

    test('with nobody behind, a low diamond does', () {
      expect(
        const DefenderTrumpsHigh(_values).advise(
          _read(
            hand: '9D JS',
            trick: [_p(_left, 'AH'), _p(_across, '9H'), _p(_right, 'KH')],
            playersAfter: const [],
          ),
        ),
        isNull,
      );
    });
  });

  group('round 2 leads', () {
    test('picker playing last lets a cheap fail trick go, throwing a fail '
        'card', () {
      // Given: 9 points on a heart lead; the picker has no hearts.
      final read = _read(
        hand: 'QS 9C',
        role: PlayRole.picker,
        trick: [_p(_left, '9H'), _p(_across, 'KH'), _p(_right, '10S')],
        playersAfter: const [],
      );

      // When
      final advice = const PickerLetsLowTrickGo(_values).advise(read);

      // Then
      expect(_played(advice), card('9C'));
      expect(advice!.reasons.join(' '), contains('Q♠'));
    });

    test('a rich trick is still trumped', () {
      expect(
        const PickerLetsLowTrickGo(_values).advise(
          _read(
            hand: 'QS 9C',
            role: PlayRole.picker,
            trick: [_p(_left, 'AH'), _p(_across, '10H'), _p(_right, 'KH')],
            playersAfter: const [],
          ),
        ),
        isNull,
      );
    });

    test('a friend\'s winner on a trump lead is not covered', () {
      final read = _read(
        hand: 'QC 8D',
        trick: [_p(_left, 'AD'), _p(_across, 'QS')],
        friends: const [_across],
      );
      expect(
        const CoverFriend(_values, isFailLeadOnly: true).advise(read),
        isNull,
      );
      expect(_played(const CoverFriend(_values).advise(read)), card('QC'));
    });

    test('a defender leads trump once few are out', () {
      final advice = const DefenderLeadsLateTrump(
        _values,
      ).advise(_read(hand: 'AS JS 9D', outstanding: 'QH 10D 8D'));
      expect(_played(advice), card('9D'));
      expect(advice!.reasons.join(' '), contains('Only 3 trump'));
    });

    test('with many trump out, a defender keeps leading fail', () {
      expect(
        const DefenderLeadsLateTrump(_values).advise(_read(hand: 'AS JS 9D')),
        isNull,
      );
    });
  });

  group('counting trump', () {
    test('schmears on a friend\'s trump once everyone behind is out of '
        'trump', () {
      // Given: the right enemy still plays, but showed out of trump.
      final read = _read(
        hand: 'AS 9C',
        legal: 'AS 9C',
        trick: [_p(_left, 'KH'), _p(_across, 'QD')],
        friends: const [_across],
        playersAfter: const [_right],
        trumpVoids: const [_right],
        isWinnerSafe: true,
      );

      // When
      final advice = const SafeSchmear(
        _values,
        CardNames(_values),
        isTrumpCounted: true,
      ).advise(read);

      // Then
      expect(_played(advice), card('AS'));
      expect(advice!.reasons.join(' '), contains('shown out of trump'));
    });

    test('without counting trump, it does not schmear there', () {
      final read = _read(
        hand: 'AS 9C',
        legal: 'AS 9C',
        trick: [_p(_left, 'KH'), _p(_across, 'QD')],
        friends: const [_across],
        playersAfter: const [_right],
        trumpVoids: const [_right],
        isWinnerSafe: true,
      );
      expect(
        const SafeSchmear(_values, CardNames(_values)).advise(read),
        isNull,
      );
    });
  });

  group('counting trump, more uses', () {
    test('no top trump is spent covering a winner nobody behind can beat', () {
      final read = _read(
        hand: 'QC 8D',
        trick: [_p(_left, 'AH'), _p(_across, 'JD')],
        friends: const [_across],
        playersAfter: const [_right],
        isWinnerSafe: true,
      );
      expect(
        const CoverFriend(_values, isTrumpCounted: true).advise(read),
        isNull,
      );
    });

    test('a defender leads an ace once the picker is out of trump', () {
      final advice = const LeadAceIntoBarePicker(
        _values,
      ).advise(_read(hand: 'AH 9S JD', isPickerOutOfTrump: true));
      expect(_played(advice), card('AH'));
      expect(advice!.reasons.join(' '), contains('out of trump'));
    });

    test('while the picker may hold trump, no such lead', () {
      expect(
        const LeadAceIntoBarePicker(_values).advise(_read(hand: 'AH 9S JD')),
        isNull,
      );
    });

    test('the picker stops leading trump once every enemy is out', () {
      final advice = const PickerCashesAcesWhenEnemiesOut(_values).advise(
        _read(
          hand: 'QS JD AC 9H',
          role: PlayRole.picker,
          areEnemiesOutOfTrump: true,
        ),
      );
      expect(_played(advice), card('AC'));
      expect(advice!.reasons.join(' '), contains('out of trump'));
    });

    test('with enemies still holding trump, the picker keeps drawing', () {
      expect(
        const PickerCashesAcesWhenEnemiesOut(
          _values,
        ).advise(_read(hand: 'QS AC', role: PlayRole.picker)),
        isNull,
      );
    });
  });
}
