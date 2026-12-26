import 'package:sheephead_protocol/sheephead_protocol.dart';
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

/// Today's four hands; the first is played from seat 2.
Map<String, Object?> _day(String date) => {
  'date': date,
  'aiVersion': 'v9',
  'hands': [
    for (final (i, seat) in const [2, 3, 0, 1].indexed)
      {'seed': 100 + i, 'seat': seat, 'best': 18, 'ai': 9, 'novice': -13.5},
  ],
};

void main() {
  final mailbox = Mailbox();
  final game = useServer(adminToken: _admin, mailer: mailbox);

  Future<String> signIn(String email) async {
    await game().requestSignIn(email);
    return (await game().followSignInLink(mailbox.lastLinkFor(email)!))!;
  }

  group('today\'s match', skip: _ambiguous, () {
    test('a signed-in player starts at the first hand, in its seat, with '
        'the computer in every other seat', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');

      // When
      final hand = (await game().playToday(session))!;

      // Then
      expect(hand.number, 1);
      expect(hand.player.seat, 2);
      expect(hand.player.latestView!.id.value, 2);
      expect(
        hand.player.seats.where((s) => s.seat != 2).map((s) => s.kind).toSet(),
        {TableSeatKind.ai},
      );
    });

    test('everyone is dealt the same cards', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final ann = await game().playToday(await signIn('ann@example.com'));

      // When
      final bo = await game().playToday(await signIn('bo@example.com'));

      // Then
      expect(bo!.code, isNot(ann!.code));
      expect(bo.player.latestView!.hand, ann.player.latestView!.hand);
    });

    test('a player who comes back is returned to their table', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');
      final first = await game().playToday(session);

      // When
      final again = await game().playToday(session);

      // Then
      expect(again!.code, first!.code);
      expect(again.number, 1);
    });

    test('a hand the computer plays for the player scores what the day '
        'says the AI scores', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');
      final hand = (await game().playToday(session))!;

      // When
      await hand.letTheComputerPlayItOut();

      // Then
      expect(await game().myDailyScores(session), [1]);
    });

    test('a finished hand leads on to the next hand, in its seat', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');
      await (await game().playToday(session))!.letTheComputerPlayItOut();

      // When
      final next = (await game().playToday(session))!;

      // Then
      expect(next.number, 2);
      expect(next.player.seat, 3);
    });

    test('once all four hands are played the day is done: each scored, and '
        'no more play', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');

      // When
      for (var hand = 0; hand < 4; hand++) {
        await (await game().playToday(session))!.letTheComputerPlayItOut();
      }

      // Then: the scores the computer gets on these seeds (the rules AI as
      // of 2026-12-25, v19; a change to its play may change them)
      expect(await game().myDailyScores(session), [1, -6, -3, 2]);
      expect(await game().playToday(session), isNull);
    });

    test('before playing, a player has no scores today', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));

      // Then
      expect(
        await game().myDailyScores(await signIn('ann@example.com')),
        <int>[],
      );
    });

    test('someone not signed in cannot play', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));

      // Then
      expect(await game().playToday('not-a-session'), isNull);
    });

    test('with no match today, there is nothing to play', () async {
      // Given
      final session = await signIn('ann@example.com');

      // Then
      expect(await game().playToday(session), isNull);
    });
  });
}
