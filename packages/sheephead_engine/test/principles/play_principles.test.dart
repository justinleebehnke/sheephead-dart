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
  Map<PlayerId, int> partnerOdds = const {},
  bool isTrickTaken = false,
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
    pickerVoidSuits: const [],
    winning: winning,
    trickPoints: trick.fold(0, (s, p) => s + _values.points(p.card)),
    winningCards: winning == null
        ? const []
        : [
            for (final c in legalCards)
              if (_values.beats(c, winning.card, trick.first.card)) c,
          ],
    isWinnerUnbeatable: isWinnerUnbeatable,
    partnerEstimates: [
      for (final MapEntry(:key, :value) in partnerOdds.entries)
        PartnerEstimateDto(playerId: key, percent: value, evidence: const []),
    ],
    isTrickTaken: isTrickTaken,
  );
}

Card? _played(AdviceDto? advice) => switch (advice?.command) {
  PlayCardCommandDto(:final card) => card,
  _ => null,
};

void main() {
  group('OnlyCard', () {
    test('plays a forced card and says it is forced', () {
      // Given
      final read = _read(hand: '9D AS', legal: '9D', trick: [_p(_right, 'QC')]);

      // When
      final advice = const OnlyCard().advise(read);

      // Then
      expect(_played(advice), card('9D'));
      expect(advice!.reasons.single, contains('only card'));
    });

    test('a last card is just played', () {
      // Given
      final read = _read(hand: '9D');

      // When
      final advice = const OnlyCard().advise(read);

      // Then
      expect(advice!.reasons.single, 'It is your last card.');
    });

    test('has nothing to say with a choice', () {
      // When
      final advice = const OnlyCard().advise(_read(hand: '9D AS'));

      // Then
      expect(advice, isNull);
    });
  });

  group('guards: each principle stays in its own situations', () {
    test('leading principles say nothing when following', () {
      // Given
      final following = _read(
        hand: 'QC 7D 9D',
        role: PlayRole.picker,
        boss: 'QC',
        trick: [_p(_right, '9S')],
      );
      final partner = _read(
        hand: 'QH 9D',
        role: PlayRole.partner,
        trick: [_p(_right, '9S')],
      );
      final defender = _read(hand: 'QH 9D', trick: [_p(_right, '9S')]);

      // Then
      expect(const PickerLeadsHighTrump(_values).advise(following), isNull);
      expect(const PickerCashesBoss(_values).advise(following), isNull);
      expect(const PartnerLeadsTrump(_values).advise(partner), isNull);
      expect(const DefenderLeadsTrump(_values).advise(defender), isNull);
      expect(
        const DefenderLeadsFail(_values, CardNames(_values)).advise(defender),
        isNull,
      );
      expect(
        const LeadCheapest(_values, CardNames(_values)).advise(defender),
        isNull,
      );
    });

    test('role principles say nothing for another role', () {
      // Given
      final defender = _read(hand: 'QH 9D 8D');
      final picker = _read(hand: 'QH 9D', role: PlayRole.picker);

      // Then
      expect(const PickerLeadsHighTrump(_values).advise(defender), isNull);
      expect(const PartnerLeadsTrump(_values).advise(defender), isNull);
      expect(const DefenderLeadsTrump(_values).advise(picker), isNull);
    });

    test('following principles say nothing when leading', () {
      // Given
      final leading = _read(hand: 'JD KD');

      // Then
      expect(const KeepHighTrump(_values).advise(leading), isNull);
      expect(
        const ThrowCheapest(_values, CardNames(_values)).advise(leading),
        isNull,
      );
      expect(
        const SafeSchmear(_values, CardNames(_values)).advise(leading),
        isNull,
      );
      expect(const CoverFriend(_values).advise(leading), isNull);
      expect(
        const GiveLittleToFriend(_values, CardNames(_values)).advise(leading),
        isNull,
      );
    });

    test('a queen schmeared while a lower card is legal is explained with '
        'its cost: a trump that could still win a trick', () {
      // Given
      final read = _read(
        hand: 'QC JC 8D',
        legal: 'QC JC 8D',
        trick: [_p(_left, '9D'), _p(_across, 'AC'), _p(_right, '7D')],
        friends: [_across, _right],
        playersAfter: const [],
        isGoingAlone: true,
        isPartnerRevealed: true,
      );

      // When
      final advice = const SafeSchmear(
        _values,
        CardNames(_values),
      ).advise(read);

      // Then
      expect(
        advice!.reasons.join(' '),
        contains('could still win a trick later'),
      );
    });

    test('a jack schmeared is not warned about', () {
      // Given
      final read = _read(
        hand: 'JC 8D',
        legal: 'JC 8D',
        trick: [_p(_left, '9D'), _p(_across, 'AC'), _p(_right, '7D')],
        friends: [_across, _right],
        playersAfter: const [],
        isGoingAlone: true,
        isPartnerRevealed: true,
      );

      // When
      final advice = const SafeSchmear(
        _values,
        CardNames(_values),
      ).advise(read);

      // Then
      expect(
        advice!.reasons.join(' '),
        isNot(contains('could still win a trick later')),
      );
    });

    test('friend principles say nothing when an enemy is winning', () {
      // Given
      final read = _read(hand: 'QS 10H', trick: [_p(_right, '10S')]);

      // Then
      expect(
        const SafeSchmear(_values, CardNames(_values)).advise(read),
        isNull,
      );
      expect(const CoverFriend(_values).advise(read), isNull);
      expect(
        const GiveLittleToFriend(_values, CardNames(_values)).advise(read),
        isNull,
      );
    });
  });

  group('explanations', () {
    test('every principle explains itself', () {
      // Given
      final cases = <(IPlayPrinciple, TableReadDto)>[
        (
          const CoverFriend(_values),
          _read(
            hand: 'QS 9D',
            trick: [_p(_right, '10H')],
            friends: const [_right],
          ),
        ),
        (
          const GiveLittleToFriend(_values, CardNames(_values)),
          _read(
            hand: '10H 9D',
            trick: [_p(_right, 'KH')],
            friends: const [_right],
          ),
        ),
        (const LeadCheapest(_values, CardNames(_values)), _read(hand: 'KS 9H')),
        (const LeadFailAce(_values), _read(hand: 'AS 9H')),
        (
          const PartnerLeadsTrump(_values),
          _read(hand: '7D 9D', role: PlayRole.partner, boss: '7D'),
        ),
        (
          const ThrowCheapest(_values, CardNames(_values)),
          _read(hand: 'AH 9H', trick: [_p(_right, 'QC')]),
        ),
      ];

      // Then
      for (final (principle, read) in cases) {
        expect(principle.advise(read)!.reasons, isNotEmpty);
      }
    });

    test(
      'a defender is reminded that fail leads keep trump for the defense',
      () {
        // When
        final defender = const LeadFailAce(
          _values,
        ).advise(_read(hand: 'AS 9H'));
        final picker = const LeadFailAce(
          _values,
        ).advise(_read(hand: 'AS 9H', role: PlayRole.picker));

        // Then
        expect(defender!.reasons.last, contains('precious few trump'));
        expect(picker!.reasons.last, isNot(contains('precious few trump')));
      },
    );

    test(
      'a defender leading points through the picker says what they carry',
      () {
        // When
        final through = const DefenderLeadsFail(
          _values,
          CardNames(_values),
        ).advise(_read(hand: 'KS 9H'));
        final pickerLast = const DefenderLeadsFail(
          _values,
          CardNames(_values),
        ).advise(_read(hand: 'KS 9H', isPickerLast: true));

        // Then
        expect(through!.reasons.last, contains('carries 4 points'));
        expect(pickerLast!.reasons.join(' '), isNot(contains('carries')));
      },
    );

    test('only a defender is told the picker is the enemy', () {
      // Given
      final trick = [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')];

      // When
      final defender = const SafeSchmear(
        _values,
        CardNames(_values),
      ).advise(_read(hand: 'AS 9S', trick: trick, friends: const [_across]));
      final partner = const SafeSchmear(_values, CardNames(_values)).advise(
        _read(
          hand: 'AS 9S',
          trick: trick,
          friends: const [_across],
          role: PlayRole.partner,
        ),
      );
      final revealed = const SafeSchmear(_values, CardNames(_values)).advise(
        _read(
          hand: 'AS 9S',
          trick: trick,
          friends: const [_across],
          isPartnerRevealed: true,
        ),
      );

      // Then
      expect(defender!.reasons.last, contains('The picker is your enemy'));
      expect(partner!.reasons.last, isNot(contains('enemy')));
      expect(revealed!.reasons.last, isNot(contains('enemy')));
    });

    test('of two equal cards it throws the one from its shortest suit, and '
        'says why', () {
      // Given: the 9♠ is the last spade.
      final read = _read(
        hand: '9S 9H KH',
        legal: '9S 9H KH',
        trick: [_p(_right, 'KC')],
      );

      // When
      final advice = ThrowCheapest(
        _values,
        const CardNames(_values, isShortSuitPreferred: true),
      ).advise(read)!;

      // Then
      expect(_played(advice), card('9S'));
      expect(advice.summary, 'Throw the 9♠');
      expect(advice.reasons.join(' '), contains('last spade'));
      expect(advice.reasons.join(' '), isNot(contains('either')));
    });

    test('two equal cards are both named, and said to be equal', () {
      // Given
      final read = _read(hand: '9S 9H', trick: [_p(_right, 'KC')]);

      // When
      final advice = ThrowCheapest(
        _values,
        const CardNames(_values),
      ).advise(read)!;

      // Then
      expect(advice.summary, 'Throw the 9♠ or the 9♥');
      expect(advice.reasons.join(' '), contains('either will do'));
    });

    test('throwing a point card says it gives away the fewest', () {
      // When
      final advice = const ThrowCheapest(
        _values,
        CardNames(_values),
      ).advise(_read(hand: 'AH AS', trick: [_p(_right, 'QC')]));

      // Then
      expect(advice!.reasons.join(' '), contains('gives away the fewest (11)'));
    });

    test('winning on the suit led is taking, not trumping in', () {
      // When
      final advice = const WinCheaply(
        _values,
      ).advise(_read(hand: 'AH 9S', legal: 'AH', trick: [_p(_right, 'KH')]));
      final overtrump = const WinCheaply(
        _values,
      ).advise(_read(hand: 'QC', trick: [_p(_right, '7D')]));

      // Then
      expect(advice!.summary, 'Take it with the A♥');
      expect(overtrump!.summary, 'Take it with the Q♣');
    });
  });

  group('PartnerLeadsTrump with more trump', () {
    test('a revealed partner with three trump still leads low', () {
      // When
      final advice = const PartnerLeadsTrump(_values).advise(
        _read(
          hand: 'QH JS 9D AS',
          role: PlayRole.partner,
          isPartnerRevealed: true,
        ),
      );

      // Then
      expect(_played(advice), card('9D'));
    });
  });

  group('PickerCashesBoss', () {
    const principle = PickerCashesBoss(_values);

    test('cashes the boss trump once few trump are out', () {
      // Given
      final read = _read(
        hand: 'QC JD 9S',
        role: PlayRole.picker,
        boss: 'QC',
        outstanding: '7D QS QH QD JC JS JH JD',
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('QC'));
      expect(advice!.reasons.join(' '), contains('highest trump left'));
    });

    test('waits while many trump are still out', () {
      // Given
      final read = _read(hand: 'QC JD 9S', role: PlayRole.picker, boss: 'QC');

      // When
      final advice = principle.advise(read);

      // Then
      expect(advice, isNull);
    });

    test('is only for the picker on lead', () {
      // Given
      final read = _read(hand: 'QC JD 9S', boss: 'QC', outstanding: '7D QS');

      // When
      final advice = principle.advise(read);

      // Then
      expect(advice, isNull);
    });
  });

  group('PickerLeadsHighTrump', () {
    const principle = PickerLeadsHighTrump(_values);

    test('leads the highest of two or more trump', () {
      // Given
      final read = _read(hand: '8D QH JS 9S', role: PlayRole.picker);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('QH'));
    });

    test('a single trump is not enough unless it is the boss', () {
      // Given
      final single = _read(hand: 'QH 9S AC', role: PlayRole.picker);
      final boss = _read(hand: 'QC 9S AC', role: PlayRole.picker, boss: 'QC');

      // When
      final withSingle = principle.advise(single);
      final withBoss = principle.advise(boss);

      // Then
      expect(withSingle, isNull);
      expect(_played(withBoss), card('QC'));
    });
  });

  group('PartnerLeadsTrump', () {
    const principle = PartnerLeadsTrump(_values);

    test('leads the boss trump when holding it', () {
      // Given
      final read = _read(hand: '7D 9D AS', role: PlayRole.partner, boss: '7D');

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('7D'));
    });

    test('otherwise leads low trump through to the picker', () {
      // Given
      final read = _read(hand: 'QH 9D AS', role: PlayRole.partner);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('9D'));
      expect(advice!.reasons.join(' '), contains('lead trump to the picker'));
    });

    test('a revealed partner with one trump leads something else', () {
      // Given
      final read = _read(
        hand: 'QH AS',
        role: PlayRole.partner,
        isPartnerRevealed: true,
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(advice, isNull);
    });
  });

  group('LeadFailAce', () {
    const principle = LeadFailAce(_values);

    test('leads an ace, preferring a suit not yet led', () {
      // Given
      final read = _read(hand: 'AS AH 9D', ledSuits: const [Suit.spades]);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('AH'));
    });

    test('has nothing to say without a fail ace, or when following', () {
      // Given
      final noAce = _read(hand: '10S 9H');
      final following = _read(hand: 'AS', trick: [_p(_right, '9S')]);

      // When
      final a = principle.advise(noAce);
      final b = principle.advise(following);

      // Then
      expect(a, isNull);
      expect(b, isNull);
    });
  });

  group('DefenderLeadsFail', () {
    const principle = DefenderLeadsFail(_values, CardNames(_values));

    test('leads the richest card of the longest suit through the picker', () {
      // Given
      final read = _read(hand: '10S KS 9S AH QD');

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('10S'));
      expect(advice!.reasons.join(' '), contains('Short to, long through'));
      expect(advice.reasons.join(' '), contains('longest suit'));
    });

    test('with the picker last, leads cheap from the shortest suit', () {
      // Given
      final read = _read(hand: '10S KS 9S KH', isPickerLast: true);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('KH'));
      expect(advice!.reasons.join(' '), contains('shortest'));
    });

    test('prefers a suit that has been led before', () {
      // Given
      final read = _read(hand: 'KS 9H', ledSuits: const [Suit.hearts]);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('9H'));
    });

    test('never leads trump while holding fail, and is only for defenders', () {
      // Given
      final onlyTrump = _read(hand: 'QC 9D');
      final picker = _read(hand: '9S', role: PlayRole.picker);

      // When
      final a = principle.advise(onlyTrump);
      final b = principle.advise(picker);

      // Then
      expect(a, isNull);
      expect(b, isNull);
    });
  });

  group('DefenderLeadsTrump', () {
    const principle = DefenderLeadsTrump(_values);

    test('with only trump, leads the boss or else the lowest', () {
      // Given
      final withBoss = _read(hand: 'QC 9D', boss: 'QC');
      final without = _read(hand: 'QH 9D');

      // When
      final a = principle.advise(withBoss);
      final b = principle.advise(without);

      // Then
      expect(_played(a), card('QC'));
      expect(_played(b), card('9D'));
    });
  });

  group('LeadCheapest', () {
    test('leads the cheapest card', () {
      // Given
      final read = _read(hand: 'KS 9H', role: PlayRole.picker);

      // When
      final advice = const LeadCheapest(
        _values,
        CardNames(_values),
      ).advise(read);

      // Then
      expect(_played(advice), card('9H'));
    });
  });

  group('SafeSchmear', () {
    const principle = SafeSchmear(_values, CardNames(_values));

    test('schmears the richest card when last behind a friend', () {
      // Given
      final read = _read(
        hand: 'AS 9S',
        legal: 'AS 9S',
        trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
        friends: const [_across],
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('AS'));
      expect(advice!.reasons.join(' '), contains('Get points home'));
    });

    test('schmears when the winner cannot be beaten', () {
      // Given
      final read = _read(
        hand: '10H 9S',
        trick: [_p(_right, 'QC')],
        friends: const [_right],
        isWinnerUnbeatable: true,
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('10H'));
    });

    test('schmears when only friends play after', () {
      // Given
      final read = _read(
        hand: '10H 9S',
        trick: [_p(_across, 'KH'), _p(_right, 'QD')],
        playersAfter: const [_left],
        friends: const [_left, _right],
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('10H'));
    });

    test('holds back when an enemy may still beat the friend', () {
      // Given
      final read = _read(
        hand: '10H 9S',
        trick: [_p(_right, 'KH')],
        friends: const [_right],
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(advice, isNull);
    });
  });

  group('SafeSchmear: thou shalt not risk thine only schmear', () {
    const doubting = SafeSchmear(
      _values,
      CardNames(_values),
      partnerDoubtLimit: 30,
    );

    test('a defender does not schmear to a "friend" who is probably the '
        'hidden partner', () {
      // Given: Across wins; the read says Across is 85% the partner
      final read = _read(
        hand: 'AS 9S',
        trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
        friends: const [_across],
        partnerOdds: {_across: 85, _left: 10, _right: 5},
      );

      // When
      final advice = doubting.advise(read);

      // Then
      expect(advice, isNull);
    });

    test('a defender schmears to a friend unlikely to be the partner', () {
      // Given
      final read = _read(
        hand: 'AS 9S',
        trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
        friends: const [_across],
        partnerOdds: {_across: 30, _left: 60, _right: 10},
      );

      // When
      final advice = doubting.advise(read);

      // Then
      expect(_played(advice), card('AS'));
    });

    test('a friend well under the limit is trusted too', () {
      // Given
      final read = _read(
        hand: 'AS 9S',
        trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
        friends: const [_across],
        partnerOdds: {_across: 5, _left: 90, _right: 5},
      );

      // When
      final advice = doubting.advise(read);

      // Then
      expect(_played(advice), card('AS'));
    });

    test('nor when a doubtful "friend" still to play could take it', () {
      // Given: Right wins and is surely a friend; Left plays after and may
      // be the partner
      final read = _read(
        hand: '10H 9S',
        trick: [_p(_across, 'KH'), _p(_right, 'QD')],
        playersAfter: const [_left],
        friends: const [_left, _right],
        partnerOdds: {_left: 60, _right: 5, _across: 35},
      );

      // When
      final advice = doubting.advise(read);

      // Then
      expect(advice, isNull);
    });

    test('says why a friend who might be the partner still gets them', () {
      // Given
      TableReadDto read(int odds) => _read(
        hand: 'AS 9S',
        trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
        friends: const [_across],
        partnerOdds: {_across: odds},
      );
      const lenient = SafeSchmear(
        _values,
        CardNames(_values),
        partnerDoubtLimit: 70,
      );

      // When
      final reasons = [
        for (final odds in [30, 31]) lenient.advise(read(odds))!.reasons.join(),
      ];

      // Then
      expect(reasons[0], isNot(contains('might be the picker\'s partner')));
      expect(reasons[1], contains('might be the picker\'s partner'));
    });

    group('while a "friend" behind might be the partner', () {
      const lenient = SafeSchmear(
        _values,
        CardNames(_values),
        partnerDoubtLimit: 70,
      );
      TableReadDto read(String hand) => _read(
        hand: hand,
        trick: [_p(_across, 'JS'), _p(_right, 'QS')],
        playersAfter: const [_left],
        friends: const [_left, _right],
        partnerOdds: {_left: 57, _right: 11},
      );

      test('gives a jack rather than a queen', () {
        // When
        final advice = lenient.advise(read('QH JH'));

        // Then
        expect(_played(advice), card('JH'));
      });

      test('leaves it to the other principles with only queens and better', () {
        // When
        final advice = lenient.advise(read('QC 7D'));

        // Then
        expect(advice, isNull);
      });

      test('does not call them a friend, and says what it risks', () {
        // When
        final reasons = lenient.advise(read('QH JH'))!.reasons.join(' ');

        // Then
        expect(reasons, isNot(contains('only friends play after you')));
        expect(reasons, contains('might be the picker\'s partner'));
      });
    });

    test('once the partner is revealed, there is no doubt left', () {
      // Given
      final read = _read(
        hand: 'AS 9S',
        trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
        friends: const [_across],
        isPartnerRevealed: true,
        partnerOdds: {_across: 85},
      );

      // When
      final advice = doubting.advise(read);

      // Then
      expect(_played(advice), card('AS'));
    });

    test('the picker\'s side is not held back: the picker trusts its own '
        'read', () {
      // Given
      final read = _read(
        hand: 'AS 9S',
        role: PlayRole.picker,
        trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
        friends: const [_across],
        partnerOdds: {_across: 92},
      );

      // When
      final advice = doubting.advise(read);

      // Then
      expect(_played(advice), card('AS'));
    });
  });

  group('SafeSchmear: never to the likelier partner', () {
    const principle = SafeSchmear(
      _values,
      CardNames(_values),
      partnerDoubtLimit: 70,
      likelierPartnerGap: 20,
    );
    AdviceDto? schmearTo(int across, int left) => principle.advise(
      _read(
        hand: 'AS 9S',
        trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
        friends: const [_across, _left],
        partnerOdds: {_across: across, _left: left},
      ),
    );

    test('holds back from one clearly likelier than the other', () {
      // When
      final advice = schmearTo(50, 30);

      // Then
      expect(advice, isNull);
    });

    test('gives to the less likely, and when there is little to tell them '
        'apart', () {
      // When
      final given = [schmearTo(30, 50), schmearTo(50, 31)];

      // Then
      expect([for (final a in given) _played(a)], cards('AS AS'));
    });
  });

  group('SchmearToLikelyPartner', () {
    const principle = SchmearToLikelyPartner(_values, CardNames(_values));
    TableReadDto picker({
      String hand = 'AS 9S',
      int odds = 60,
      List<PlayerId> playersAfter = const [],
      PlayRole role = PlayRole.picker,
    }) => _read(
      hand: hand,
      role: role,
      trick: [_p(_left, 'KS'), _p(_across, 'QC'), _p(_right, '10S')],
      playersAfter: playersAfter,
      friends: const [],
      partnerOdds: {_across: odds, _left: 100 - odds},
    );

    test('a picker gives their points to a probable partner', () {
      // When
      final advice = principle.advise(picker());

      // Then
      expect(_played(advice), card('AS'));
    });

    test('not on a weaker guess', () {
      // When
      final advice = principle.advise(picker(odds: 59));

      // Then
      expect(advice, isNull);
    });

    test('keeps queens and better', () {
      // When
      final advice = principle.advise(picker(hand: 'QH 9D'));

      // Then
      expect(_played(advice), card('9D'));
    });

    test('is only for the picker', () {
      // When
      final advice = principle.advise(picker(role: PlayRole.defender));

      // Then
      expect(advice, isNull);
    });
  });

  group('PickerTakesATrick', () {
    // A friend leads, an enemy follows, the partner (right) is winning,
    // and the picker plays last.
    final trick = [_p(_left, 'AC'), _p(_across, '9C'), _p(_right, '8D')];
    TableReadDto picker({
      bool isTrickTaken = false,
      List<PlayerId>? playersAfter,
      String hand = 'AH QS JH 9D',
      PlayRole role = PlayRole.picker,
    }) => _read(
      hand: hand,
      trick: trick,
      role: role,
      friends: const [_right],
      playersAfter: playersAfter ?? const [],
      isTrickTaken: isTrickTaken,
    );

    test('a picker with no trick yet takes a sure one, as cheaply as they '
        'can', () {
      // When
      final advice = const PickerTakesATrick(_values).advise(picker());

      // Then
      expect(_played(advice), card('9D'));
    });

    test('says the no-trick penalty is why', () {
      // When
      final advice = const PickerTakesATrick(_values).advise(picker());

      // Then
      expect(advice!.reasons.join(' '), contains('no trick'));
    });

    test('leaves it to the others once the picker has a trick', () {
      // When
      final advice = const PickerTakesATrick(
        _values,
      ).advise(picker(isTrickTaken: true));

      // Then
      expect(advice, isNull);
    });

    test('waits while someone still plays after the picker', () {
      // When
      final advice = const PickerTakesATrick(
        _values,
      ).advise(picker(playersAfter: const [_across]));

      // Then
      expect(advice, isNull);
    });

    test('is only for the picker', () {
      // When
      final advice = const PickerTakesATrick(
        _values,
      ).advise(picker(role: PlayRole.partner));

      // Then
      expect(advice, isNull);
    });

    test('stays out of it when the picker cannot win the trick', () {
      // When
      final advice = const PickerTakesATrick(
        _values,
      ).advise(picker(hand: 'AH 10S KH'));

      // Then
      expect(advice, isNull);
    });
  });

  group('CoverFriend', () {
    const principle = CoverFriend(_values);

    test('covers a friend\'s rich trick with a top trump', () {
      // Given
      final read = _read(
        hand: 'QS 9D',
        trick: [_p(_right, '10H')],
        friends: const [_right],
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('QS'));
    });

    test('doesn\'t cover a cheap trick or with a lesser trump', () {
      // Given
      final cheap = _read(
        hand: 'QS 9D',
        trick: [_p(_right, '9H')],
        friends: const [_right],
      );
      final lesser = _read(
        hand: 'JS 9D',
        trick: [_p(_right, '10H')],
        friends: const [_right],
      );

      // When
      final a = principle.advise(cheap);
      final b = principle.advise(lesser);

      // Then
      expect(a, isNull);
      expect(b, isNull);
    });
  });

  group('GiveLittleToFriend', () {
    test('plays the cheapest card under a friend', () {
      // Given
      final read = _read(
        hand: '10H 9D',
        trick: [_p(_right, 'KH')],
        friends: const [_right],
      );

      // When
      final advice = const GiveLittleToFriend(
        _values,
        CardNames(_values),
      ).advise(read);

      // Then
      expect(_played(advice), card('9D'));
    });
  });

  group('WinCheaply', () {
    const principle = WinCheaply(_values);

    test('beats an enemy with the cheapest winning card', () {
      // Given
      final read = _read(
        hand: 'QC JH 8D 9S',
        legal: 'QC JH 8D',
        trick: [_p(_right, 'KH')],
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('8D'));
      expect(advice!.summary, 'Trump in with the 8♦');
    });

    test('only promises help from behind when a friend is there', () {
      // When
      final noFriend = const WinCheaply(_values).advise(
        _read(
          hand: '8D 9S',
          legal: '8D',
          trick: [_p(_left, 'KH')],
          playersAfter: const [_across],
        ),
      );
      final friend = const WinCheaply(_values).advise(
        _read(
          hand: '8D 9S',
          legal: '8D',
          trick: [_p(_left, 'KH')],
          playersAfter: const [_across],
          friends: const [_across],
        ),
      );
      final last = const WinCheaply(_values).advise(
        _read(
          hand: '8D 9S',
          legal: '8D',
          trick: [_p(_left, 'KH')],
          playersAfter: const [],
        ),
      );

      // Then
      expect(noFriend!.reasons.last, contains('may not hold'));
      expect(friend!.reasons.last, contains('a friend behind you'));
      expect(last!.reasons.last, contains('for sure'));
    });

    test('has nothing to say when nothing wins', () {
      // Given
      final read = _read(hand: '9S', trick: [_p(_right, 'AS')]);

      // When
      final advice = principle.advise(read);

      // Then
      expect(advice, isNull);
    });
  });

  group('KeepHighTrump', () {
    test(
      'follows a trump lead with the lowest trump, not the fewest points',
      () {
        // Given
        final read = _read(hand: 'JD KD', trick: [_p(_right, 'QC')]);

        // When
        final advice = const KeepHighTrump(_values).advise(read);

        // Then
        expect(_played(advice), card('KD'));
      },
    );
  });

  group('ThrowCheapest', () {
    test('throws the cheapest card it cannot win with', () {
      // Given
      final read = _read(
        hand: 'AH 9H',
        trick: [_p(_right, 'QC')],
        legal: 'AH 9H',
      );

      // When
      final advice = const ThrowCheapest(
        _values,
        CardNames(_values),
      ).advise(read);

      // Then
      expect(_played(advice), card('9H'));
    });
  });

  group('LeasterPlay', () {
    const principle = LeasterPlay(_values);

    test('stays out of other hands', () {
      // Given
      final read = _read(hand: '9S');

      // When
      final advice = principle.advise(read);

      // Then
      expect(advice, isNull);
    });

    test('leads the weakest card', () {
      // Given
      final read = _read(hand: 'QC 9S', isLeaster: true);

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('9S'));
    });

    test('ducks with its richest losing card', () {
      // Given
      final read = _read(
        hand: '10H KH',
        trick: [_p(_right, 'AH')],
        isLeaster: true,
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('10H'));
    });

    test('forced to win, wins with the fewest points', () {
      // Given
      final read = _read(
        hand: 'QC 9D',
        trick: [_p(_right, '9S')],
        isLeaster: true,
      );

      // When
      final advice = principle.advise(read);

      // Then
      expect(_played(advice), card('9D'));
    });
  });

  group('PrincipledPlayAdvisor', () {
    test('the first principle that applies decides', () {
      // Given
      final advisor =
          PrincipledPlayAdvisor(_FixedReader(_read(hand: 'AS 9S')), [
            _Never(),
            const LeadFailAce(_values),
            const LeadCheapest(_values, CardNames(_values)),
          ]);

      // When
      final advice = advisor.advise(_view());

      // Then
      expect(_played(advice), card('AS'));
    });

    test('has nothing to say outside trick play', () {
      // Given
      final advisor = PrincipledPlayAdvisor(
        _FixedReader(_read(hand: 'AS')),
        const [LeadCheapest(_values, CardNames(_values))],
      );

      // When
      final advice = advisor.advise(_view(phase: const PickPhaseViewDto()));

      // Then
      expect(advice, isNull);
    });
  });

  group('tutor candidates', () {
    test('a defender switched to low leads leads the lowest of the suit', () {
      // Given: the picker plays before friends, so v7 leads rich.
      final read = _read(hand: 'KS 9S AH');

      // When
      final low = const DefenderLeadsFail(
        _values,
        CardNames(_values),
        isLowestLed: true,
      ).advise(read);

      // Then
      expect(_played(low), card('9S'));
    });

    test('switched to tens first, a schmear plays a ten before an ace', () {
      // Given
      final read = _read(
        hand: 'AS 10H 9C',
        trick: [_p(_left, '9H'), _p(_across, 'QC')],
        friends: const [_across],
        isWinnerUnbeatable: true,
        legal: 'AS 10H 9C',
      );

      // When
      final advice = const SafeSchmear(
        _values,
        CardNames(_values),
        isTenFirst: true,
      ).advise(read);

      // Then
      expect(_played(advice), card('10H'));
      expect(advice!.reasons.join(' '), contains('ace'));
    });
  });
}

PlayerViewDto _view({PhaseViewDto phase = const TrickPlayPhaseViewDto()}) =>
    PlayerViewDto(
      id: _me,
      hand: const [],
      opponents: const [],
      isMyTurnToAct: true,
      phase: phase,
    );

class _FixedReader implements ITableReader {
  _FixedReader(this._read);

  final TableReadDto _read;

  @override
  TableReadDto read(PlayerViewDto view, TrickPlayPhaseViewDto phase) => _read;
}

class _Never implements IPlayPrinciple {
  @override
  AdviceDto? advise(TableReadDto read) => null;
}
