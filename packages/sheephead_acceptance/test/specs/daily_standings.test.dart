import 'package:test/test.dart';

import '../support/harness.dart';

const _admin = 'maintainer-secret';

/// Noon in US Central time on [date], when the server calls it that day.
DateTime _noonOn(String date) => DateTime.parse('${date}T18:00:00Z');

/// A one-hand day; the day says the AI scores [ai] on it.
Map<String, Object?> _day(String date, {int ai = 0}) => {
  'date': date,
  'aiVersion': 'v16',
  'hands': [
    {'seed': 100, 'seat': 2, 'best': 18, 'ai': ai, 'novice': -1.0},
  ],
};

void main() {
  final mailbox = Mailbox();
  final clock = TestClock(_noonOn('2026-12-07'));
  final game = useServer(adminToken: _admin, mailer: mailbox, clock: clock);

  Future<String> signIn(String email, String name) async {
    await game().requestSignIn(email);
    final session = (await game().followSignInLink(
      mailbox.lastLinkFor(email)!,
    ))!;
    await game().chooseName(session, name);
    return session;
  }

  /// Plays [date]'s one-hand match, on which the AI scores [ai].
  Future<void> finishOn(String date, String session, {int ai = 0}) async {
    clock.time = _noonOn(date);
    await game().uploadDay(_admin, _day(date, ai: ai));
    await (await game().playToday(session))!.letTheComputerPlayItOut();
  }

  group('this week\'s standings', () {
    test('rank everyone who finished three days this week by their average '
        'against the AI, by name', () async {
      // Given: both play the same hand each day, but on Monday the AI
      // scored 20 less, so Ann is 20 ahead that day
      final ann = await signIn('ann@example.com', 'Ann');
      final bo = await signIn('bo@example.com', 'Bo');
      await finishOn('2026-12-07', ann, ai: -20);
      for (final date in ['2026-12-08', '2026-12-09']) {
        await finishOn(date, ann);
        await finishOn(date, bo);
      }
      await finishOn('2026-12-10', bo);

      // When
      final rows = (await game().standings(ann, thisWeek: true))!;

      // Then
      expect(
        [for (final r in rows) (r.place, r.name, r.days, r.isMe)],
        [(1, 'Ann', 3, true), (2, 'Bo', 3, false)],
      );
      expect(rows[0].avgVsAi - rows[1].avgVsAi, closeTo(20 / 3, 0.01));
    });

    test('a player with fewer days is not placed', () async {
      // Given
      final ann = await signIn('ann@example.com', 'Ann');
      await finishOn('2026-12-07', ann);
      await finishOn('2026-12-08', ann);

      // When
      final rows = (await game().standings(ann, thisWeek: true))!;

      // Then
      expect(rows, isEmpty);
    });
  });

  test('last week\'s days count all time, not this week', () async {
    // Given: three days last week, two this week
    final ann = await signIn('ann@example.com', 'Ann');
    for (final date in [
      '2026-12-04',
      '2026-12-05',
      '2026-12-06',
      '2026-12-07',
      '2026-12-08',
    ]) {
      await finishOn(date, ann);
    }

    // When
    final week = (await game().standings(ann, thisWeek: true))!;
    final allTime = (await game().standings(ann, thisWeek: false))!;

    // Then
    expect(week, isEmpty);
    expect([for (final r in allTime) (r.name, r.days)], [('Ann', 5)]);
  });

  test('someone not signed in sees no standings', () async {
    // Then
    expect(await game().standings('not-a-session', thisWeek: true), isNull);
  });
}
