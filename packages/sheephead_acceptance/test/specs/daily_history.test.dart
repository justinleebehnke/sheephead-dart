import 'package:test/test.dart';

import '../support/harness.dart';

const _admin = 'maintainer-secret';

/// Noon in US Central time on [date], when the server calls it that day.
DateTime _noonOn(String date) => DateTime.parse('${date}T18:00:00Z');

/// A day of four hands, each of which the day says the AI scores 1.
Map<String, Object?> _day(String date) => {
  'date': date,
  'aiVersion': 'v16',
  'hands': [
    for (final (i, seat) in const [2, 3, 0, 1].indexed)
      {'seed': 100 + i, 'seat': seat, 'best': 18, 'ai': 1, 'novice': -1.0},
  ],
};

void main() {
  final mailbox = Mailbox();
  final clock = TestClock(_noonOn('2026-12-04'));
  final game = useServer(adminToken: _admin, mailer: mailbox, clock: clock);

  setUp(() => clock.time = _noonOn('2026-12-04'));

  Future<String> signIn(String email) async {
    await game().requestSignIn(email);
    return (await game().followSignInLink(mailbox.lastLinkFor(email)!))!;
  }

  Future<void> playHands(String session, int count) async {
    for (var hand = 0; hand < count; hand++) {
      await (await game().playToday(session))!.letTheComputerPlayItOut();
    }
  }

  /// Plays the whole match on [date]; the player's total that day.
  Future<int> finishMatchOn(String date, String session) async {
    clock.time = _noonOn(date);
    await game().uploadDay(_admin, _day(date));
    await playHands(session, 4);
    final scores = (await game().myDailyScores(session))!;
    return scores.fold<int>(0, (a, b) => a + b);
  }

  group('my daily history', () {
    test('a player who finished the match on two days sees both, newest '
        'first, each with their points beside the AI\'s', () async {
      // Given
      final session = await signIn('ann@example.com');
      final first = await finishMatchOn('2026-12-04', session);
      final second = await finishMatchOn('2026-12-05', session);

      // When
      final history = (await game().myDailyHistory(session))!;

      // Then
      expect(history.days.map((d) => d.date), ['2026-12-05', '2026-12-04']);
      expect(history.days.map((d) => d.points), [second, first]);
      expect(history.days.map((d) => d.ai), [4, 4]);
      expect(history.days.map((d) => d.vsAi), [second - 4, first - 4]);
    });

    test('a day the player did not finish is not listed', () async {
      // Given
      final session = await signIn('ann@example.com');
      final finished = await finishMatchOn('2026-12-04', session);
      clock.time = _noonOn('2026-12-05');
      await game().uploadDay(_admin, _day('2026-12-05'));
      await playHands(session, 2);

      // When
      final history = (await game().myDailyHistory(session))!;

      // Then
      expect(history.days.map((d) => d.date), ['2026-12-04']);
      expect(history.daysPlayed, 1);
      expect(history.avgVsAi, finished - 4);
    });

    test('the history counts streaks across the days', () async {
      // Given
      final session = await signIn('ann@example.com');
      await finishMatchOn('2026-12-04', session);
      await finishMatchOn('2026-12-05', session);
      await finishMatchOn('2026-12-06', session);

      // When
      await finishMatchOn('2026-12-08', session);

      // Then
      final history = (await game().myDailyHistory(session))!;
      expect(history.streak, 1);
      expect(history.bestStreak, 3);
    });

    test('someone not signed in has no history', () async {
      // Then
      expect(await game().myDailyHistory('not-a-session'), isNull);
    });
  });
}
