import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_server/src/training_desk.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  @override
  DateTime now() => DateTime.utc(2026, 12, 5);
}

TrainingDesk _desk([MemoryRecordStore? store]) =>
    TrainingDesk(store ?? MemoryRecordStore(), _FakeClock());

const _progress = {
  'Ann': {
    'unlockAll': false,
    'stars': {'trump-fail': 3},
  },
};

void main() {
  test('nobody has training progress until they save some', () {
    // Then
    expect(_desk().progressFor('ann@example.com'), isNull);
  });

  test('saved progress is kept', () {
    // Given
    final desk = _desk();

    // When
    final isSaved = desk.save('ann@example.com', _progress);

    // Then
    expect((isSaved, desk.progressFor('ann@example.com')), (true, _progress));
  });

  test('progress that is not an object is refused', () {
    // When
    final isSaved = _desk().save('ann@example.com', 'stars');

    // Then
    expect(isSaved, isFalse);
  });

  test('progress too big to be real is refused', () {
    // When
    final isSaved = _desk().save('ann@example.com', {'x': 'y' * 70000});

    // Then
    expect(isSaved, isFalse);
  });

  test('progress outlives the server', () {
    // Given
    final store = MemoryRecordStore();
    _desk(store).save('ann@example.com', _progress);

    // When
    final again = _desk(store);

    // Then
    expect(again.progressFor('ann@example.com'), _progress);
  });
}
