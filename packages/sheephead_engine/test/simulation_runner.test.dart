import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _runner = SimulationRunner(EngineFactory(), AiFactory());

SimulationResultDto _run(
  List<AiKind> seats, {
  int games = 40,
  int seed = 1,
  GameConfig? config,
}) => _runner.run(
  SimulationRequestDto(
    config: config ?? GameConfig.spitzer4(roundsPerGame: 1),
    seats: seats,
    games: games,
    seed: seed,
  ),
);

const _allRandom = [AiKind.random, AiKind.random, AiKind.random, AiKind.random];
const _oneRules = [AiKind.rules, AiKind.random, AiKind.random, AiKind.random];

void main() {
  test('reports how many games were played', () {
    expect(_run(_allRandom, games: 3).games, 3);
  });

  test('a table of one kind is one standing covering every seat', () {
    final standing = _run(_allRandom, games: 3).standings.single;
    expect(standing.kind, AiKind.random);
    expect(standing.seatsPlayed, 12);
  });

  test('points are zero-sum across the table', () {
    expect(_run(_allRandom).standings.single.totalPoints, 0);
    final mixed = _run(_oneRules).standings;
    expect(mixed.fold<int>(0, (sum, s) => sum + s.totalPoints), 0);
  });

  test('each kind is tallied by the seats it occupied', () {
    final standings = _run(_oneRules, games: 5).standings;
    expect(standings.map((s) => s.kind), [AiKind.rules, AiKind.random]);
    expect(standings.map((s) => s.seatsPlayed), [5, 15]);
  });

  test('every game has at least one winner', () {
    final standing = _run(_allRandom, games: 10).standings.single;
    expect(standing.gamesWon, greaterThanOrEqualTo(10));
    expect(standing.gamesWon, lessThan(40));
  });

  test('the same seed gives the same result', () {
    expect(
      _run(_oneRules).standings.first.totalPoints,
      _run(_oneRules).standings.first.totalPoints,
    );
  });

  test('a different seed plays different games', () {
    expect(
      _run(_oneRules, seed: 1).standings.first.totalPoints,
      isNot(_run(_oneRules, seed: 2).standings.first.totalPoints),
    );
  });

  test('seats rotate, so a kind does not always sit in the same place', () {
    // The passive AI never picks; only the rules AI's position decides who
    // deals to whom, so a fixed seat and a rotating one play out differently.
    const seats = [
      AiKind.rules,
      AiKind.passive,
      AiKind.passive,
      AiKind.passive,
    ];
    final one = _run(seats, games: 1, seed: 2).standings.first.totalPoints;
    final four = _run(seats, games: 4, seed: 2).standings.first;
    expect(four.seatsPlayed, 4);
    expect(four.totalPoints, isNot(one * 4));
  });

  test('the rules AI beats the random baseline by a clear margin', () {
    final standings = _run(_oneRules, games: 200, seed: 11).standings;
    final rules = standings.first;
    final random = standings.last;
    expect(rules.totalPoints / rules.seatsPlayed, greaterThan(3));
    expect(random.totalPoints, isNegative);
    expect(rules.gamesWon / rules.seatsPlayed, greaterThan(0.6));
  });

  test('two configs can be compared: a rule switched off changes the '
      'outcome', () {
    final withSteal = _run(_oneRules, games: 20);
    final withoutSteal = _run(
      _oneRules,
      games: 20,
      config: GameConfig.spitzer4(
        roundsPerGame: 1,
        isStealTheBlindEnabled: false,
      ),
    );

    expect(
      withoutSteal.standings.first.totalPoints,
      isNot(withSteal.standings.first.totalPoints),
    );
  });

  group('AiFactory', () {
    const factory = AiFactory();
    final config = GameConfig.spitzer4();

    test('builds each kind of AI', () {
      expect(factory.createAi(AiKind.random, config, seed: 1), isA<RandomAi>());
      expect(
        factory.createAi(AiKind.passive, config, seed: 1),
        isA<PassiveAi>(),
      );
      expect(factory.createAi(AiKind.rules, config, seed: 1), isA<AdvisedAi>());
    });

    test(
      'the principled AI plays whole games, the same way for the same seed',
      () {
        SimulationResultDto run() => _runner.run(
          SimulationRequestDto(
            config: config,
            seats: const [
              AiKind.rules,
              AiKind.random,
              AiKind.rules,
              AiKind.random,
            ],
            games: 20,
            seed: 3,
          ),
        );

        final first = run();
        final second = run();

        expect(
          first.standings.map((s) => s.totalPoints),
          second.standings.map((s) => s.totalPoints),
        );
      },
    );

    test('the advisor recommends what the rules AI does', () {
      final session = const EngineFactory().createSession(
        config,
        const EngineFactory().createShuffler(4),
      );
      final view = session.viewFor(const PlayerId(1));
      final advice = factory.createAdvisor(config).advise(view)!;
      final decision = factory
          .createAi(AiKind.rules, config, seed: 0)
          .decidePick(view);

      expect(advice.command.runtimeType, decision.runtimeType);
      expect(advice.reasons, isNotEmpty);
    });
  });
}
