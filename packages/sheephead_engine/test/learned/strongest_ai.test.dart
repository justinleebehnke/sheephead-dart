import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

void main() {
  test('the strongest AI plays a whole game to its end', () {
    // Given
    final config = GameConfig.spitzer4(roundsPerGame: 1);
    const engines = EngineFactory();
    const ais = AiFactory();
    final session = engines.createSession(config, engines.createShuffler(5));
    final players = [
      for (var seat = 0; seat < 4; seat++)
        ais.createPlayer(
          session,
          PlayerId(seat),
          ais.createAi(
            seat.isEven ? AiKind.strongest : AiKind.rules,
            config,
            seed: seat,
          ),
        ),
    ];
    players.forEach(session.addObserver);

    // When
    for (final player in players) {
      player.onChanged();
    }

    // Then
    expect(
      session.viewFor(const PlayerId(0)).phase,
      isA<GameResultPhaseViewDto>(),
    );
  });
}
