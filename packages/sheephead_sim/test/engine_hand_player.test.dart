import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_sim/sheephead_sim.dart';
import 'package:test/test.dart';

/// The real AI factory, noting the seed each AI is made with.
class _SeedNotingAis implements IAiFactory {
  final seeds = <int>[];
  static const _real = AiFactory();

  @override
  ISheepheadAi createAi(AiKind kind, GameConfig config, {required int seed}) {
    seeds.add(seed);
    return _real.createAi(kind, config, seed: seed);
  }

  @override
  IGameObserver createPlayer(
    IGameSession session,
    PlayerId id,
    ISheepheadAi ai,
  ) => _real.createPlayer(session, id, ai);

  @override
  IAdvisor createAdvisor(GameConfig config) => _real.createAdvisor(config);

  @override
  IEqualCards createEqualCards(GameConfig config) =>
      _real.createEqualCards(config);
}

void main() {
  final hand = EngineHandPlayer(
    const EngineFactory(),
    const AiFactory(),
    GameConfig.daily(),
  );

  test('the AI and a novice each score the hand, the same way '
      'every time', () {
    // Then
    expect(hand.playAi(20, 2), hand.playAi(20, 2));
    expect(hand.playNovice(20, 2, 3), hand.playNovice(20, 2, 3));
  });

  test('the strongest AI scores the hand the same way every time', () {
    // Then
    expect(hand.playStrong(20, 2), hand.playStrong(20, 2));
  });

  test('novices differ from run to run, as each blunders differently', () {
    // When
    final scores = {
      for (var run = 0; run < 30; run++) hand.playNovice(3, 3, run),
    };

    // Then
    expect(scores.length, greaterThan(1));
  });

  test('each AI is seeded as the server seeds a table\'s AI, seed + seat, '
      'so a daily hand on the server is the hand analysed here', () {
    // Given
    final ais = _SeedNotingAis();
    final player = EngineHandPlayer(
      const EngineFactory(),
      ais,
      GameConfig.daily(),
    );

    // When
    player.playAi(20, 1);

    // Then
    expect(ais.seeds, [20, 21, 22, 23]);
  });
}
