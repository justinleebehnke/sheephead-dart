import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  @override
  DateTime now() => DateTime.utc(2026, 12, 2, 10);
}

class _FakeTokens implements ITokenSource {
  var _n = 0;
  @override
  String token() => 'id${_n++}';
  @override
  String tableCode() => 'ABCD';
}

void main() {
  late MemoryRecordStore store;
  late FeedbackDesk desk;

  setUp(() {
    store = MemoryRecordStore();
    desk = FeedbackDesk(store, _FakeTokens(), _FakeClock(), adminToken: 'k');
  });

  test('a report is kept with an id and when it arrived', () {
    // When
    final id = desk.receive({'comment': 'hi'});

    // Then
    expect(id, 'id0');
    expect(store.all().single, {
      'comment': 'hi',
      'id': 'id0',
      'receivedAt': '2026-12-02T10:00:00.000Z',
    });
  });

  test('anything but a JSON object is refused', () {
    expect(desk.receive([1, 2]), isNull);
    expect(store.all(), isEmpty);
  });

  test('the maintainer\'s token reads the reports; any other does not', () {
    // Given
    desk.receive({'comment': 'hi'});

    // Then
    expect(desk.reports('k'), hasLength(1));
    expect(desk.reports('guess'), isNull);
  });

  test('with no maintainer token set, nobody reads them', () {
    // Given
    final closed = FeedbackDesk(store, _FakeTokens(), _FakeClock());

    // Then
    expect(closed.reports(''), isNull);
  });
}
