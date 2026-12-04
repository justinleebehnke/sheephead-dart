import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _id = PlayerId(1);

const _view = PlayerViewDto(
  id: _id,
  hand: [],
  opponents: [],
  isMyTurnToAct: true,
  phase: PickPhaseViewDto(),
);

/// Answers every decision with the same command.
class _FakeAi implements ISheepheadAi {
  const _FakeAi(this._answer);

  final CommandDto _answer;

  @override
  CommandDto decidePick(PlayerViewDto view) => _answer;
  @override
  CommandDto decideBury(PlayerViewDto view) => _answer;
  @override
  CommandDto declareSteal(PlayerViewDto view) => _answer;
  @override
  CommandDto decidePlay(PlayerViewDto view) => _answer;
}

/// Rolls the given numbers in turn.
class _FakeRandom implements Random {
  _FakeRandom(this._rolls);

  final List<double> _rolls;
  var _next = 0;

  @override
  double nextDouble() => _rolls[_next++];

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  int nextInt(int max) => throw UnimplementedError();
}

const _good = PassCommandDto(_id);
const _blunder = PickCommandDto(_id);

BlunderingAi _ai(List<double> rolls) => BlunderingAi(
  const _FakeAi(_good),
  const _FakeAi(_blunder),
  _FakeRandom(rolls),
  rate: 0.25,
);

void main() {
  test('a roll under the rate is a blunder', () {
    // Given
    final ai = _ai([0.2]);

    // When
    final decision = ai.decidePick(_view);

    // Then
    expect(decision, same(_blunder));
  });

  test('a roll at the rate or above is the good decision', () {
    // Given
    final ai = _ai([0.25, 0.9]);

    // When
    final decisions = [ai.decidePick(_view), ai.decidePick(_view)];

    // Then
    expect(decisions, [same(_good), same(_good)]);
  });

  test('every kind of decision can be a blunder', () {
    // Given
    final ai = _ai([0, 0, 0, 0]);

    // When
    final decisions = [
      ai.decidePick(_view),
      ai.decideBury(_view),
      ai.declareSteal(_view),
      ai.decidePlay(_view),
    ];

    // Then
    expect(decisions, everyElement(same(_blunder)));
  });
}
