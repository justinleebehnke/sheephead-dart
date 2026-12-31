import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

const _me = PlayerId(0);

/// Hands count 21, 23 and 26: 1, 3 and 6 over first seat's 20.
const _oneOver = 'QH JC 10D 9D AC AS';
const _threeOver = '7D QS QH 9D 9C 9S';
const _sixOver = 'QC 7D JC AD 9C 9S';

PassedHandDto _passed(int player, String hand, {int seat = 0}) =>
    PassedHandDto(playerId: PlayerId(player), seat: seat, cards: cards(hand));

bool _isTimid({int passOuts = 0, List<PassedHandDto> passed = const []}) {
  final config = GameConfig.spitzer4();
  return TimidTableReader(
    PickCounter(config, TrumpEvaluator(config.trumpOrder)),
  ).isTimid(
    PlayerViewDto(
      id: _me,
      hand: const [],
      opponents: const [],
      isMyTurnToAct: true,
      phase: const PickPhaseViewDto(),
      passOuts: passOuts,
      passedHands: passed,
    ),
  );
}

void main() {
  test('a table is not timid before it has shown anything', () {
    expect(_isTimid(), isFalse);
  });

  test('one sign is not enough: a pass-out, or one good hand passed', () {
    expect(_isTimid(passOuts: 1), isFalse);
    expect(_isTimid(passed: [_passed(1, _sixOver)]), isFalse);
  });

  test('two signs of any kind make a timid table', () {
    expect(_isTimid(passOuts: 2), isTrue);
    expect(_isTimid(passOuts: 1, passed: [_passed(1, _sixOver)]), isTrue);
    expect(
      _isTimid(passed: [_passed(1, _sixOver), _passed(1, _sixOver)]),
      isTrue,
    );
  });

  test('a passed hand is a sign from 3 over what its seat needed', () {
    expect(_isTimid(passOuts: 1, passed: [_passed(2, _threeOver)]), isTrue);
    expect(_isTimid(passOuts: 1, passed: [_passed(2, _oneOver)]), isFalse);
  });

  test('the seat it was passed from sets the bar: 1 over in first seat is 7 '
      'over in third', () {
    expect(
      _isTimid(passOuts: 1, passed: [_passed(2, _oneOver, seat: 2)]),
      isTrue,
    );
  });

  test('my own passes say nothing about the others', () {
    expect(_isTimid(passOuts: 1, passed: [_passed(0, _sixOver)]), isFalse);
  });
}
