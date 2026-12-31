import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
final _reader = PartnerReader(
  GameConfig.spitzer4(),
  const CardValues(_trump, TrickResolver(_trump)),
);

PlayedCardDto _p(PlayerId id, String c) =>
    PlayedCardDto(playerId: id, card: card(c));

TakenTrickDto _taken(List<PlayedCardDto> plays) =>
    TakenTrickDto(plays: plays, winnerId: plays.first.playerId, points: 0);

/// The right-hand player picked; the viewer defends unless told otherwise.
Map<PlayerId, PartnerEstimateDto> _estimate({
  String hand = '9S',
  List<PlayedCardDto> trick = const [],
  List<TakenTrickDto> history = const [],
  bool alone = false,
  bool isLeaster = false,
  bool isPicker = false,
  PhaseViewDto? phase,
  PartnerReader? reader,
}) {
  final picker = isPicker ? _me : _right;
  final estimates = (reader ?? _reader).estimate(
    PlayerViewDto(
      id: _me,
      hand: cards(hand),
      isMyTurnToAct: false,
      isLeaster: isLeaster,
      isIPicker: isPicker,
      isIGoingAlone: isPicker && alone,
      opponents: [
        for (final (id, seat) in [
          (_left, RelativeSeat.left),
          (_across, RelativeSeat.across),
          (_right, RelativeSeat.right),
        ])
          SeatedPlayer(
            id: id,
            seat: seat,
            isPassed: false,
            isDealer: false,
            isPicker: id == picker,
            isGoingAlone: id == picker && alone,
          ),
      ],
      phase: phase ?? TrickPlayPhaseViewDto(trick: trick, history: history),
    ),
  );
  return {for (final e in estimates) e.playerId: e};
}

void main() {
  test('with nothing played, the odds follow where the J♦ can be', () {
    // When: the J♦ is in a 6-card hand, or kept secretly by the picker
    // (about 22% of the time in simulated play).
    final odds = _estimate();

    // Then
    expect(odds.keys, [_left, _across]);
    expect(odds[_left]!.percent, 39);
    expect(odds[_across]!.percent, 39);
    expect(odds[_left]!.evidence.first, startsWith('Nothing yet'));
    expect(odds[_left]!.evidence.last, contains('about 22% likely'));
  });

  test('the picker weighs all three other players', () {
    // When
    final odds = _estimate(isPicker: true);

    // Then
    expect(odds.keys, [_left, _across, _right]);
    expect(odds.values.map((e) => e.percent).fold(0, (a, b) => a + b), 100);
  });

  test('leading trump looks like the partner, and says so', () {
    // When
    final odds = _estimate(trick: [_p(_across, '9D')]);

    // Then
    expect(odds[_across]!.percent, 81);
    expect(odds[_left]!.percent, 12);
    expect(
      odds[_across]!.evidence.first,
      contains('Led trump (the 9♦) in trick 1'),
    );
    expect(
      odds[_left]!.evidence,
      contains(
        'The player across from you looks like the partner, which '
        'makes this player less likely.',
      ),
    );
  });

  test('schmearing the picker looks like the partner', () {
    // When
    final odds = _estimate(
      trick: [_p(_right, 'AS'), _p(_me, '9S'), _p(_left, '10S')],
    );

    // Then
    expect(odds[_left]!.percent, 58);
    expect(odds[_left]!.evidence.first, contains('Put 10 points (the 10♠)'));
  });

  test('playing something else when the J♦ could have been played is a small '
      'sign of a defender', () {
    // When: left is out of spades, so could have trumped with the J♦
    final odds = _estimate(trick: [_p(_me, 'AS'), _p(_left, '9D')], hand: '9H');

    // Then
    expect(odds[_left]!.percent, lessThan(odds[_across]!.percent));
    expect(
      odds[_left]!.evidence.first,
      startsWith('Could have played the J♦ in trick 1'),
    );
  });

  test('following a fail suit says nothing: the J♦ could not be played', () {
    // When
    final odds = _estimate(trick: [_p(_me, 'AS'), _p(_left, 'KS')], hand: '9H');

    // Then
    expect(odds[_left]!.percent, odds[_across]!.percent);
  });

  test('the network\'s own odds stay as it learned them', () {
    // Given
    final reader = PartnerReader.forNetwork(
      GameConfig.spitzer4(),
      const CardValues(_trump, TrickResolver(_trump)),
    );

    // When: a trump lead, 92% by the odds it was trained on
    final odds = _estimate(trick: [_p(_across, 'QS')], reader: reader);

    // Then
    expect(odds[_across]!.percent, 92);
  });

  test('leading a fail suit looks like a defender', () {
    // When
    final odds = _estimate(trick: [_p(_left, 'AH')]);

    // Then
    expect(odds[_left]!.percent, lessThan(odds[_across]!.percent));
    expect(
      odds[_left]!.evidence.first,
      contains('Led a fail suit (the A♥) in trick 1'),
    );
  });

  test('leading a fail suit looks like a defender with the picker last '
      'too', () {
    // When: the player on the picker's left leads, so the picker plays last.
    final odds = _estimate(isPicker: true, trick: [_p(_left, 'AH')]);

    // Then
    expect(odds[_left]!.percent, lessThan(odds[_across]!.percent));
    expect(odds[_left]!.evidence.first, contains('usually leads trump'));
  });

  test('beating the picker looks like a defender', () {
    // When
    final odds = _estimate(
      trick: [_p(_right, 'QD'), _p(_me, '9S'), _p(_left, 'QC')],
    );

    // Then
    expect(odds[_left]!.percent, 20);
    expect(odds[_left]!.evidence.first, contains('acting like a defender'));
  });

  test('beating the picker says only what happened, not who took it', () {
    // Given: the picker leads, left beats it, across overtakes left.
    final trick = [_p(_right, 'AD'), _p(_me, '9S'), _p(_left, 'JS')];

    // When
    final odds = _estimate(trick: [...trick, _p(_across, 'QH')]);

    // Then
    expect(
      odds[_left]!.evidence.first,
      "Beat the picker's A♦ with the J♠ in trick 1: acting like a defender.",
    );
  });

  test(
    'feeding points to a trick the picker is losing looks like a defender',
    () {
      // When
      final odds = _estimate(
        history: [
          _taken([
            _p(_right, 'KH'),
            _p(_me, 'AH'),
            _p(_left, '9H'),
            _p(_across, '10H'),
          ]),
        ],
      );

      // Then
      expect(odds[_across]!.evidence.first, contains('helping the defense'));
      expect(odds[_across]!.percent, 18);
      expect(odds[_left]!.percent, 52);
    },
  );

  test('not following trump rules a player out', () {
    // When
    final odds = _estimate(
      history: [
        _taken([
          _p(_right, 'QC'),
          _p(_me, '9D'),
          _p(_left, '8D'),
          _p(_across, '9S'),
        ]),
      ],
    );

    // Then: the J♦ is with the player on the left (6 cards) or the picker (who holds it about 22% of the time).
    expect(odds[_across]!.percent, 0);
    expect(odds[_across]!.evidence.first, contains("can't hold the J♦"));
    expect(odds[_left]!.percent, 56);
    expect(
      odds[_left]!.evidence,
      contains(
        "The player across from you can't hold the J♦, which makes "
        'this player likelier.',
      ),
    );
  });

  test(
    'to the picker, two players out of trump make the third the partner',
    () {
      // When
      final odds = _estimate(
        isPicker: true,
        history: [
          _taken([
            _p(_me, 'QC'),
            _p(_left, '9S'),
            _p(_across, '9H'),
            _p(_right, '8D'),
          ]),
        ],
      );

      // Then
      expect(odds[_left]!.percent, 0);
      expect(odds[_across]!.percent, 0);
      expect(odds[_right]!.percent, 100);
    },
  );

  test('a picker out of trump is not secretly holding the J♦', () {
    // When
    final odds = _estimate(
      history: [
        _taken([
          _p(_left, '9D'),
          _p(_across, '8D'),
          _p(_right, '9S'),
          _p(_me, 'KD'),
        ]),
      ],
    );

    // Then
    expect(odds[_left]!.percent + odds[_across]!.percent, 100);
    expect(odds[_left]!.evidence.last, contains("isn't secretly holding"));
  });

  test('a picker holding the J♦ is told they play alone', () {
    // When
    final odds = _estimate(isPicker: true, hand: 'JD QC');

    // Then
    expect(odds[_left]!.evidence.single, contains('you are playing alone'));
  });

  test('the J♦ settles it', () {
    // When
    final odds = _estimate(
      history: [
        _taken([
          _p(_left, 'JD'),
          _p(_across, '9D'),
          _p(_right, 'QC'),
          _p(_me, '8D'),
        ]),
      ],
    );

    // Then
    expect(odds[_left]!.percent, 100);
    expect(odds[_across]!.percent, 0);
    expect(odds[_left]!.evidence.single, 'Played the J♦ in trick 1.');
  });

  test('holding the J♦, the viewer knows nobody else is the partner', () {
    // When
    final odds = _estimate(hand: 'JD 9S');

    // Then
    expect(odds.values.map((e) => e.percent), [0, 0]);
    expect(odds[_left]!.evidence.single, contains('you are the partner'));
  });

  test('no estimates when there can be no partner, or outside trick play', () {
    // Then
    expect(_estimate(alone: true), isEmpty);
    expect(_estimate(isLeaster: true), isEmpty);
    expect(_estimate(phase: const PickPhaseViewDto()), isEmpty);
  });
}
