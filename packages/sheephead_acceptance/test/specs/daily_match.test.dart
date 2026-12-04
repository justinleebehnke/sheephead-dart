import 'package:test/test.dart';

import '../support/harness.dart';

/// Today, as the server counts days: in US Central time, five hours behind
/// UTC in summer and six in winter. The two agree except for one hour each
/// night, so a spec run then is skipped rather than flaky.
String _today() => _hoursBehindUtc(6);
String _hoursBehindUtc(int hours) => DateTime.now()
    .toUtc()
    .subtract(Duration(hours: hours))
    .toIso8601String()
    .substring(0, 10);
final _ambiguous = _hoursBehindUtc(5) != _hoursBehindUtc(6);

Map<String, Object?> _day(String date) => {
  'date': date,
  'aiVersion': 'v9',
  'hands': [
    for (var seat = 0; seat < 4; seat++)
      {'seed': 100 + seat, 'seat': seat, 'best': 18, 'ai': 9, 'novice': -13.5},
  ],
};

void main() {
  final game = useServer(adminToken: 'maintainer-secret');

  test(
    'the maintainer uploads a day, and players are told today\'s match '
    'without its secrets',
    skip: _ambiguous,
    () async {
      // Given
      final uploaded = await game().uploadDay(
        'maintainer-secret',
        _day(_today()),
      );

      // When
      final today = await game().todaysMatch();

      // Then
      expect(uploaded, isTrue);
      expect(today, {'date': _today(), 'hands': 4});
    },
  );

  test('a day uploaded for another date is not today\'s match', () async {
    // Given
    await game().uploadDay('maintainer-secret', _day('2001-01-01'));

    // Then
    expect(await game().todaysMatch(), isNull);
  });

  test('nobody else can upload a day', () async {
    // When
    final uploaded = await game().uploadDay('a guess', _day(_today()));

    // Then
    expect(uploaded, isFalse);
    expect(await game().todaysMatch(), isNull);
  });

  test('an upload that is not a day is refused', () async {
    // When
    final uploaded = await game().uploadDay('maintainer-secret', {'x': 1});

    // Then
    expect(uploaded, isFalse);
  });
}
