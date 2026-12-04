import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_server/src/name_desk.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  @override
  DateTime now() => DateTime.utc(2026, 12, 3);
}

NameDesk _desk([MemoryRecordStore? store]) =>
    NameDesk(store ?? MemoryRecordStore(), _FakeClock());

void main() {
  test('nobody has a name until they choose one', () {
    // Then
    expect(_desk().nameFor('ann@example.com'), isNull);
  });

  test('a chosen name is kept, trimmed', () {
    // Given
    final desk = _desk();

    // When
    final taken = desk.choose('ann@example.com', '  Grandma Ann ');

    // Then
    expect(taken, isTrue);
    expect(desk.nameFor('ann@example.com'), 'Grandma Ann');
  });

  test('the latest name is the one used', () {
    // Given
    final desk = _desk()..choose('ann@example.com', 'Ann');

    // When
    desk.choose('ann@example.com', 'Annie');

    // Then
    expect(desk.nameFor('ann@example.com'), 'Annie');
  });

  test('a name is 2 to 20 characters once trimmed, and text', () {
    // Given
    final desk = _desk();

    // When
    final taken = [
      desk.choose('a@example.com', ' A '),
      desk.choose('a@example.com', 'A' * 21),
      desk.choose('a@example.com', 42),
      desk.choose('b@example.com', 'Bo'),
      desk.choose('c@example.com', 'C' * 20),
    ];

    // Then
    expect(taken, [false, false, false, true, true]);
    expect(desk.nameFor('a@example.com'), isNull);
  });

  test('names outlive a restart', () {
    // Given
    final store = MemoryRecordStore();
    _desk(store).choose('ann@example.com', 'Ann');

    // When
    final restarted = _desk(store);

    // Then
    expect(restarted.nameFor('ann@example.com'), 'Ann');
  });
}
