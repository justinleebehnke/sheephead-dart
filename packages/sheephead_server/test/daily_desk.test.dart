import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  DateTime at = DateTime.utc(2026, 12, 4, 10);
  @override
  DateTime now() => at;
}

Map<String, Object?> _day(String date, {int seed = 100}) => {
  'date': date,
  'aiVersion': 'v9',
  'hands': [
    for (var seat = 0; seat < 4; seat++)
      {'seed': seed + seat, 'seat': seat, 'best': 18, 'ai': 9, 'novice': -1.5},
  ],
};

void main() {
  late MemoryRecordStore store;
  late _FakeClock clock;
  late DailyDesk desk;

  setUp(() {
    store = MemoryRecordStore();
    clock = _FakeClock();
    desk = DailyDesk(store, clock, const DailyDayCodec(), adminToken: 'k');
  });

  test('the maintainer\'s day is kept, with when it was uploaded', () {
    // When
    final taken = desk.upload('k', _day('2026-12-04'));

    // Then
    expect(taken, isTrue);
    expect(store.all().single['date'], '2026-12-04');
    expect(store.all().single['uploadedAt'], '2026-12-04T10:00:00.000Z');
  });

  test('today\'s match is told without its seeds or scores', () {
    // Given
    desk.upload('k', _day('2026-12-04'));

    // Then
    expect(desk.todaysMatch(), {'date': '2026-12-04', 'hands': 4});
  });

  test('another day\'s upload is not today\'s match', () {
    // Given
    desk.upload('k', _day('2026-12-05'));

    // Then
    expect(desk.todaysMatch(), isNull);
  });

  test('today turns over at midnight Central, not midnight UTC', () {
    // Given
    desk.upload('k', _day('2026-12-05'));

    // When
    clock.at = DateTime.utc(2026, 12, 5, 5, 59);
    final before = desk.todaysMatch();
    clock.at = DateTime.utc(2026, 12, 5, 6);
    final after = desk.todaysMatch();

    // Then
    expect(before, isNull);
    expect(after, {'date': '2026-12-05', 'hands': 4});
  });

  test('in summer, Central midnight is an hour earlier in UTC', () {
    // Given
    desk.upload('k', _day('2026-07-05'));

    // When
    clock.at = DateTime.utc(2026, 7, 5, 4, 59);
    final before = desk.todaysMatch();
    clock.at = DateTime.utc(2026, 7, 5, 5);
    final after = desk.todaysMatch();

    // Then
    expect(before, isNull);
    expect(after, {'date': '2026-07-05', 'hands': 4});
  });

  test('summer time starts the second Sunday in March and ends the first '
      'Sunday in November', () {
    // Given
    desk.upload('k', _day('2026-03-08'));
    desk.upload('k', _day('2026-11-02'));

    // When
    clock.at = DateTime.utc(2026, 3, 8, 6);
    final march = desk.todaysMatch();
    clock.at = DateTime.utc(2026, 11, 2, 6);
    final november = desk.todaysMatch();

    // Then
    expect(march, {'date': '2026-03-08', 'hands': 4});
    expect(november, {'date': '2026-11-02', 'hands': 4});
  });

  test('a day uploaded again replaces the earlier one', () {
    // Given
    desk.upload('k', _day('2026-12-04'));

    // When
    desk.upload('k', _day('2026-12-04', seed: 500));

    // Then
    expect(desk.dayFor('2026-12-04')!.hands.first.seed, 500);
  });

  test('only the maintainer can upload, and only a day', () {
    // Then
    expect(desk.upload('a guess', _day('2026-12-04')), isFalse);
    expect(desk.upload('k', {'x': 1}), isFalse);
    expect(store.all(), isEmpty);
  });

  test('with no maintainer token set, nobody can upload', () {
    // Given
    final open = DailyDesk(store, clock, const DailyDayCodec());

    // Then
    expect(open.upload('', _day('2026-12-04')), isFalse);
  });

  test('in a year whose March and November start midweek, summer still '
      'starts the second Sunday in March, not before', () {
    // Given: 2027 summer time starts Sunday 14 March
    desk.upload('k', _day('2027-03-10'));
    desk.upload('k', _day('2027-03-15'));

    // When
    clock.at = DateTime.utc(2027, 3, 10, 5);
    final stillWinter = desk.todaysMatch();
    clock.at = DateTime.utc(2027, 3, 15, 5);
    final summer = desk.todaysMatch();

    // Then
    expect(stillWinter, isNull);
    expect(summer, {'date': '2027-03-15', 'hands': 4});
  });
}
