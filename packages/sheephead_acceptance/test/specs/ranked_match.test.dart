import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final mailbox = Mailbox();
  final game = useServer(
    mailer: mailbox,
    rankedGrace: const Duration(milliseconds: 300),
  );

  Future<String> signIn(String email) async {
    await game().requestSignIn(email);
    return (await game().followSignInLink(mailbox.lastLinkFor(email)!))!;
  }

  group('a ranked match', () {
    test('a signed-in player starts at hand 1 of 20, with the computer in '
        'every other seat', () async {
      // Given
      final session = await signIn('ann@example.com');

      // When
      final hand = (await game().playRanked(session))!;

      // Then
      expect(hand.number, 1);
      expect(
        hand.player.seats
            .where((s) => s.seat != hand.player.seat)
            .map((s) => s.kind)
            .toSet(),
        {TableSeatKind.ai},
      );
      expect((await game().myRankedMatch(session))!.length, 20);
    });

    test('a hand handed to the computer is finished by it, as the AI would '
        'play it, and counts less 3 for leaving', () async {
      // Given
      final session = await signIn('ann@example.com');
      final hand = (await game().playRanked(session))!;

      // When
      await hand.letTheComputerPlayItOut();

      // Then
      final scored = (await game().myRankedMatch(session))!.hands.single;
      expect(scored.points, scored.ai);
      expect((scored.vsAi, scored.hasLeft), (-3, true));
    });

    test('a player who drops off and stays away has the computer finish '
        'the hand for them, and it counts as left', () async {
      // Given
      final session = await signIn('ann@example.com');
      final hand = (await game().playRanked(session))!;

      // When
      await hand.player.dropsConnection();

      // Then
      final scored = await game().rankedHandScored(session);
      expect((scored.points - scored.ai, scored.hasLeft), (0, true));
    });

    test('a finished hand leads on to the next, one seat round', () async {
      // Given
      final session = await signIn('ann@example.com');
      final first = (await game().playRanked(session))!;
      await first.letTheComputerPlayItOut();

      // When
      final next = (await game().playRanked(session))!;

      // Then
      expect(next.number, 2);
      expect(next.player.seat, (first.player.seat + 1) % 4);
    });

    test('a player who comes back is returned to their table', () async {
      // Given
      final session = await signIn('ann@example.com');
      final first = (await game().playRanked(session))!;

      // When
      final again = (await game().playRanked(session))!;

      // Then
      expect(again.code, first.code);
    });

    test(
      'after 20 hands the match is over, and the next starts a new one',
      () async {
        // Given
        final session = await signIn('ann@example.com');
        for (var i = 0; i < 20; i++) {
          await (await game().playRanked(session))!.letTheComputerPlayItOut();
        }
        final finished = (await game().myRankedMatch(session))!;

        // When
        final next = (await game().playRanked(session))!;

        // Then
        expect(finished.hands, hasLength(20));
        expect(next.number, 1);
      },
    );

    test('a player is rated by their average against the AI a hand, '
        'provisional at first', () async {
      // Given
      final session = await signIn('ann@example.com');
      await (await game().playRanked(session))!.letTheComputerPlayItOut();

      // When
      final rating = (await game().myRankedMatch(session))!.rating;

      // Then
      expect(
        (rating.hands, rating.perHand, rating.isProvisional),
        (1, -3.0, true),
      );
    });

    test('a player who finishes a match this week is on this week\'s '
        'standings, by name, but not yet all time', () async {
      // Given
      final session = await signIn('ann@example.com');
      await game().chooseName(session, 'Ann');
      for (var i = 0; i < 20; i++) {
        await (await game().playRanked(session))!.letTheComputerPlayItOut();
      }

      // When
      final week = (await game().rankedStandings(session, thisWeek: true))!;
      final allTime = (await game().rankedStandings(session, thisWeek: false))!;

      // Then
      expect(
        [for (final r in week) (r.place, r.name, r.hands, r.perHand, r.isMe)],
        [(1, 'Ann', 20, -3.0, true)],
      );
      expect(allTime, isEmpty);
    });

    test('someone not signed in cannot play', () async {
      // Then
      expect(await game().playRanked('not-a-session'), isNull);
      expect(await game().myRankedMatch('not-a-session'), isNull);
      expect(
        await game().rankedStandings('not-a-session', thisWeek: true),
        isNull,
      );
    });
  });
}
