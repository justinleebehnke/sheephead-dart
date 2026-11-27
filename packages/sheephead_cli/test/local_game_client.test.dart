import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

void main() {
  final session = const EngineFactory().createSession(
    GameConfig.spitzer4(),
    const EngineFactory().createShuffler(1),
  );

  test('shows the engine\'s view for its own seat', () {
    final client = LocalGameClient(session, const PlayerId(1));
    expect(client.view.isMyTurnToAct, isTrue);
    expect(
      LocalGameClient(session, const PlayerId(2)).view.isMyTurnToAct,
      isFalse,
    );
  });

  test('passes commands to the engine and returns its answer', () async {
    final client = LocalGameClient(session, const PlayerId(2));
    final result = await client.submit(const PassCommandDto(PlayerId(2)));
    expect((result as Rejected).reason, 'Not your turn to pick or pass');
  });
}
