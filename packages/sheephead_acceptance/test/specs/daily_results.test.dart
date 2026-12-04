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

  Future<String> signIn(String email) async {
    await game().requestSignIn(email);
    return (await game().followSignInLink(mailbox.lastLinkFor(email)!))!;
  }

  Future<void> playHands(String session, int count) async {
    for (var hand = 0; hand < count; hand++) {
      await (await game().playToday(session))!.letTheComputerPlayItOut();
    }
  }

  group('today\'s results', skip: _ambiguous, () {
    test('after a hand, the player sees their score beside the best '
        'possible, the AI\'s and a novice\'s', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');

      // When
      await playHands(session, 1);

      // Then
      final results = (await game().myDailyResults(session))!;
      expect(results.hands, [
        {
          'points': 2,
          'best': 10,
          'ai': 0,
          'novice': -1.5,
          'moments': <Object?>[],
          'seed': 100,
          'seat': 2,
        },
      ]);
    });

    test('a finished hand names its deal and seat, so the player can '
        'practise it again with helps on', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');

      // When
      await playHands(session, 2);

      // Then
      final hands = (await game().myDailyResults(session))!.hands;
      expect(
        [
          for (final hand in hands) [hand['seed'], hand['seat']],
        ],
        [
          [100, 2],
          [101, 3],
        ],
      );
    });

    test('before the day is finished, the player has no rank', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');

      // When
      await playHands(session, 3);

      // Then
      expect((await game().myDailyResults(session))!.place, isNull);
    });

    test('once the day is finished, the player is ranked among everyone '
        'who finished it; equal totals share a place', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final ann = await signIn('ann@example.com');
      final bo = await signIn('bo@example.com');
      final cy = await signIn('cy@example.com');
      await playHands(bo, 4);
      await playHands(cy, 2);

      // When
      await playHands(ann, 4);

      // Then
      final results = (await game().myDailyResults(ann))!;
      expect([results.place, results.of], [1, 2]);
    });

    test('a hand played as the AI would has no costly moments', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');

      // When
      await playHands(session, 1);

      // Then
      final hand = (await game().myDailyResults(session))!.hands.single;
      expect(hand['moments'], isEmpty);
    });

    test('a choice that cost the player is shown afterwards: what they did, '
        'what the AI chose and why, and what each scored', () async {
      // Given: the first hand is one the AI passes, and picking it costs
      await game().uploadDay(_admin, {
        ..._day(_today),
        'hands': [
          {'seed': 104, 'seat': 1, 'best': 0, 'ai': -1, 'novice': -9.0},
          ...(_day(_today)['hands']! as List).skip(1),
        ],
      });
      final session = await signIn('ann@example.com');
      final hand = (await game().playToday(session))!;

      // When
      await hand.player.picks();
      await hand.letTheComputerPlayItOut();

      // Then
      final results = (await game().myDailyResults(session))!;
      final moment = ((results.hands.single['moments']! as List).single as Map);
      expect(moment['played'], {'type': 'pick'});
      expect(moment['ai'], {'type': 'pass'});
      expect([moment['points'], moment['inHindsight']], [-14, -1]);
      expect(moment['summary'], 'Pass');
      expect(moment['reasons'], isNotEmpty);
    });

    test('finishing today\'s match starts a streak', () async {
      // Given
      await game().uploadDay(_admin, _day(_today));
      final session = await signIn('ann@example.com');
      await playHands(session, 3);
      final before = (await game().myDailyResults(session))!.streak;

      // When
      await playHands(session, 1);

      // Then
      expect(before, 0);
      expect((await game().myDailyResults(session))!.streak, 1);
    });
  });
}
