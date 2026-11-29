import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));
final _reader = TableReader(GameConfig.spitzer4(), _values);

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
}) => _reader.read(
  PlayerViewDto(
    id: _me,
    hand: cards(hand),
    isMyTurnToAct: true,
    isIPicker: picker == _me,
    isIGoingAlone: picker == _me && alone,
    isIPartner: isPartner,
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
}
