import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  @override
  DateTime now() => DateTime.utc(2026, 12, 2, 10);
}

class _FakeIds implements ITokenSource {
  @override
  String token() => 'x1';
  @override
  String tableCode() => 'ABCD';
}

void main() {
  late MemoryRecordStore store;
  late GameArchiveDesk desk;

  setUp(() {
    store = MemoryRecordStore();
    desk = GameArchiveDesk(store, _FakeIds(), _FakeClock(), adminToken: 'k');
  });

  test('a game is kept with when it was archived and by which server', () {
    // When
    desk.archive({'code': 'ABCD', 'moves': <Object?>[]});

    // Then
    expect(store.all().single, {
      'code': 'ABCD',
      'moves': <Object?>[],
      'archivedAt': '2026-12-02T10:00:00.000Z',
      'version': sheepheadVersion,
    });
  });

  test('only the maintainer\'s token reads the archive', () {
    // Given
    desk.archive({'code': 'ABCD'});

    // Then
    expect(desk.games('k'), hasLength(1));
    expect(desk.games('guess'), isNull);
    expect(GameArchiveDesk(store, _FakeIds(), _FakeClock()).games(''), isNull);
  });
}
