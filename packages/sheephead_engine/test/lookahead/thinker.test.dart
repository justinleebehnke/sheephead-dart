import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

IThinker _thinker({int seed = 1}) =>
    const ThinkerFactory(AiFactory()).create(GameConfig.spitzer4(), seed: seed);

AdviceDto? _think(PlayerViewDto view, {int steps = 60, int seed = 1}) {
  final thought = _thinker(seed: seed).begin(view)!;
  for (var i = 0; i < steps; i++) {
    thought.step();
  }
  return thought.advice;
}

void main() {
  test('gives an ace to a friend\'s sure trick rather than save it for the '
      'last', () {
    // Given: across, a friend, wins with the A♠; the picker (right) and the
    // left have played, and the viewer has no spades
    final view = trickView(
      hand: 'AH 9H',
      picker: 3,
      history: ['9C KC AC 10C', '8D QS KD 10D', '7D QH QD JC', 'JS JH AD 9D'],
      trick: '9S AS KS',
    );

    // When
    final advice = _think(view);

    // Then
    expect((advice!.command as PlayCardCommandDto).card, card('AH'));
  });

  test('the same seed thinks the same', () {
    // Given
    final view = trickView(hand: 'QC AS KH 9H 9S 8D');

    // When
    final both = [_think(view), _think(view)];

    // Then
    expect(both[0]!.reasons, both[1]!.reasons);
  });

  test('has nothing to think about with one card to play', () {
    // Given
    final view = trickView(hand: 'QC AS', legal: 'AS');

    // When
    final thought = _thinker().begin(view);

    // Then
    expect(thought, isNull);
  });

  test('has nothing to think about between equal cards', () {
    // Given: the Q♣ and the 7♦ are the two top trump
    final view = trickView(hand: 'QC 7D');

    // When
    final thought = _thinker().begin(view);

    // Then
    expect(thought, isNull);
  });

  test('has nothing to think about in a Leaster', () {
    // Given
    final view = trickView(hand: 'QC AS', isLeaster: true);

    // When
    final thought = _thinker().begin(view);

    // Then
    expect(thought, isNull);
  });

  test('has nothing to think about when picking', () {
    // Given
    final session = const EngineFactory().createSession(
      GameConfig.spitzer4(),
      const EngineFactory().createShuffler(1),
    );

    // When
    final thought = _thinker().begin(session.viewFor(const PlayerId(1)));

    // Then
    expect(thought, isNull);
  });

  test('thinks for any seat at a table of five', () {
    // Given: a dealer-sits game played by the AI until seat 4 may choose
    final config = GameConfig.spitzer4(seatCount: 5);
    const ais = AiFactory();
    final session = const EngineFactory().createSession(
      config,
      const EngineFactory().createShuffler(3),
    );
    final players = [
      for (var i = 0; i < 4; i++)
        ais.createPlayer(
          session,
          PlayerId(i),
          ais.createAi(AiKind.rules, config, seed: i),
        ),
    ]..forEach(session.addObserver);
    final me = ais.createAi(AiKind.rules, config, seed: 4);
    for (final p in players) {
      p.onChanged();
    }

    // When
    AdviceDto? advice;
    for (var i = 0; i < 20 && advice == null; i++) {
      final view = session.viewFor(const PlayerId(4));
      if (!view.isMyTurnToAct) break;
      final thought = const ThinkerFactory(
        ais,
      ).create(config, seed: 1).begin(view);
      for (var s = 0; s < 40; s++) {
        thought?.step();
      }
      advice = thought?.advice;
      session.submit(switch (view.phase) {
        PickPhaseViewDto() => me.decidePick(view),
        BuryPhaseViewDto() => me.decideBury(view),
        StealPhaseViewDto() => me.declareSteal(view),
        _ => me.decidePlay(view),
      });
    }

    // Then
    expect(advice, isNotNull);
  });
}
