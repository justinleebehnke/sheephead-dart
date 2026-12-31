import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  DateTime time = DateTime.utc(2027, 1, 10);
  @override
  DateTime now() => time;
}

/// Seeds 1, 2, 3, …
class _FakeSeeds implements ISeedSource {
  var _last = 0;
  @override
  int next() => ++_last;
}

Map<String, Object?> _tournament({
  String id = 'jan',
  String startsAt = '2027-01-09T00:00:00Z',
  String endsAt = '2027-01-31T00:00:00Z',
}) => {'id': id, 'name': 'January', 'startsAt': startsAt, 'endsAt': endsAt};

void main() {
  late MemoryRecordStore store;
  late _FakeClock clock;
  late TournamentDesk desk;

  setUp(() {
    store = MemoryRecordStore();
    clock = _FakeClock();
    desk = TournamentDesk(store, clock, _FakeSeeds(), adminToken: 'admin');
  });

  test('before any tournament there is none', () {
    // Then
    expect(desk.current(), isNull);
  });

  test('the maintainer creates a tournament of 80 freshly dealt hands', () {
    // When
    final taken = desk.create('admin', _tournament());

    // Then
    final t = desk.current()!;
    expect(taken, isTrue);
    expect(
      (t.id, t.name, t.startsAt, t.endsAt),
      (
        'jan',
        'January',
        '2027-01-09T00:00:00.000Z',
        '2027-01-31T00:00:00.000Z',
      ),
    );
    expect(t.seeds, [for (var i = 1; i <= 80; i++) i]);
  });

  test('taking one again changes its name and times but keeps its hands', () {
    // Given
    desk.create('admin', _tournament());

    // When
    desk.create('admin', _tournament(endsAt: '2027-01-30T23:59:00Z'));

    // Then
    final t = desk.current()!;
    expect(t.endsAt, '2027-01-30T23:59:00.000Z');
    expect(t.seeds, [for (var i = 1; i <= 80; i++) i]);
  });

  test('no one else can create one', () {
    // When
    final taken = desk.create('guess', _tournament());

    // Then
    expect((taken, desk.current()), (false, null));
  });

  test('with no maintainer\'s secret set, no one can', () {
    // Given
    desk = TournamentDesk(store, clock, _FakeSeeds());

    // When
    final taken = desk.create('', _tournament());

    // Then
    expect(taken, isFalse);
  });

  test('a tournament must have an id, a name, and a deadline after its '
      'start', () {
    // Then
    expect(desk.create('admin', {'id': 'x'}), isFalse);
    expect(
      desk.create(
        'admin',
        _tournament(startsAt: '2027-01-09T00:00:00Z', endsAt: '2027-01-08'),
      ),
      isFalse,
    );
    expect(desk.current(), isNull);
  });

  test('one that has not started yet is not current', () {
    // When
    desk.create('admin', _tournament(startsAt: '2027-01-11T00:00:00Z'));

    // Then
    expect(desk.current(), isNull);
  });

  test('the one started most recently is current, even once over', () {
    // Given
    desk.create(
      'admin',
      _tournament(
        id: 'old',
        startsAt: '2027-01-01T00:00:00Z',
        endsAt: '2027-01-05T00:00:00Z',
      ),
    );
    desk.create(
      'admin',
      _tournament(
        id: 'new',
        startsAt: '2027-01-06T00:00:00Z',
        endsAt: '2027-01-08T00:00:00Z',
      ),
    );
    desk.create('admin', _tournament(id: 'soon', startsAt: '2027-01-20'));

    // Then
    expect(desk.current()!.id, 'new');
  });

  test('tournaments outlive the desk', () {
    // Given
    desk.create('admin', _tournament());

    // When
    final again = TournamentDesk(store, clock, _FakeSeeds());

    // Then
    expect(again.current()!.seeds.first, 1);
  });
}
