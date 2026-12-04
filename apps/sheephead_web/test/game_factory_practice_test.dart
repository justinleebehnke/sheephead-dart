import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;
  @override
  void remember(String code, String token) {}
}

// Practice is offline: the server is never reached.
final _games = GameFactory(Uri.parse('http://unused.invalid'), _NoSeats());

void main() {
  test('a practised hand is the daily hand: the same deal, from the same '
      'seat, with helps on', () {
    // Given
    const engines = EngineFactory();
    final daily = engines
        .createSession(GameConfig.daily(), engines.createShuffler(104))
        .viewFor(const PlayerId(1));

    // When
    final controller = _games.practice(seed: 104, seat: 1);
    addTearDown(controller.dispose);

    // Then
    expect(controller.view.id, const PlayerId(1));
    expect(controller.view.hand, daily.hand);
    expect(controller.areHelpsAllowed, isTrue);
  });
}
