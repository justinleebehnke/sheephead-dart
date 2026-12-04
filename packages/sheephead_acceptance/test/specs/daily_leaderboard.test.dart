import 'package:test/test.dart';

import '../support/harness.dart';

/// Today in US Central time (see daily_match.test.dart); specs skip the
/// one hour a night when it is unclear.
String _hoursBehindUtc(int hours) => DateTime.now()
    .toUtc()
    .subtract(Duration(hours: hours))
    .toIso8601String()
    .substring(0, 10);
final _today = _hoursBehindUtc(6);
final _ambiguous = _hoursBehindUtc(5) != _hoursBehindUtc(6);

const _admin = 'maintainer-secret';

/// Today's four hands, each with what the day's analysis found possible.
Map<String, Object?> _day(String date) => {
  'date': date,
  'aiVersion': 'v9',
  'hands': [
    for (final (i, seat) in const [2, 3, 0, 1].indexed)
      {
        'seed': 100 + i,
        'seat': seat,
        'best': 10 + i,
        'ai': i,
        'novice': -1.5 - i,
      },
  ],
};

void main() {
  final mailbox = Mailbox();
  final game = useServer(adminToken: _admin, mailer: mailbox);

  Future<String> signIn(String email, {String? name}) async {
    await game().requestSignIn(email);
    final session = (await game().followSignInLink(
      mailbox.lastLinkFor(email)!,
    ))!;
    if (name != null) await game().chooseName(session, name);
    return session;
  }

  Future<void> playHands(String session, int count) async {
    for (var hand = 0; hand < count; hand++) {
      await (await game().playToday(session))!.letTheComputerPlayItOut();
    }
  }

  group('today\'s leaderboard', skip: _ambiguous, () {
    test('is kept from a player until they finish the day, so it cannot '
        'sway their play', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final ann = await signIn('ann@example.com', name: 'Ann');

      // When
      await playHands(ann, 3);

      // Then
      expect(await game().todaysLeaderboard(ann), isNull);
    });

    test('lists everyone who finished, by the name they chose, never their '
        'email, with the player marked; equal totals share a place', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final ann = await signIn('ann@example.com', name: 'Ann');
      final bo = await signIn('bo@example.com', name: 'Bo');
      final cy = await signIn('cy@example.com', name: 'Cy');
      await playHands(bo, 4);
      await playHands(cy, 2);

      // When
      await playHands(ann, 4);

      // Then
      final rows = (await game().todaysLeaderboard(ann))!;
      expect(
        {for (final row in rows) (row.place, row.name, row.isMe)},
        {(1, 'Ann', true), (1, 'Bo', false)},
      );
    });

    test('a player who has chosen no name is shown as "A player"', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final ann = await signIn('ann@example.com', name: 'Ann');
      final bo = await signIn('bo@example.com');
      await playHands(bo, 4);

      // When
      await playHands(ann, 4);

      // Then
      final rows = (await game().todaysLeaderboard(ann))!;
      expect(rows.map((r) => r.name), containsAll(['Ann', 'A player']));
      expect(rows.map((r) => r.name), isNot(contains('bo@example.com')));
    });
  });
}
