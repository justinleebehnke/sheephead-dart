import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _view = PlayerViewDto(
  id: PlayerId(1),
  hand: [],
  opponents: [],
  isMyTurnToAct: true,
  phase: PickPhaseViewDto(),
);

/// Answers every decision with its own name, as a pick by that seat.
class _FakeAi implements ISheepheadAi {
  const _FakeAi(this.seat);

  final int seat;
  CommandDto get _answer => PickCommandDto(PlayerId(seat));

  @override
  CommandDto decidePick(PlayerViewDto view) => _answer;
  @override
  CommandDto decideBury(PlayerViewDto view) => _answer;
  @override
  CommandDto declareSteal(PlayerViewDto view) => _answer;
  @override
  CommandDto decidePlay(PlayerViewDto view) => _answer;
}

void main() {
  test('each kind of decision is made by its own AI', () {
    // Given
    const ai = PerDecisionAi(
      pick: _FakeAi(1),
      bury: _FakeAi(2),
      steal: _FakeAi(3),
      play: _FakeAi(4),
    );

    // When
    final deciders = [
      ai.decidePick(_view),
      ai.decideBury(_view),
      ai.declareSteal(_view),
      ai.decidePlay(_view),
    ].map((c) => (c as PickCommandDto).playerId.value);

    // Then
    expect(deciders, [1, 2, 3, 4]);
  });
}
