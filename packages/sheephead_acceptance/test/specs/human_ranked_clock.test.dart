import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final mailbox = Mailbox();
  final game = useServer(mailer: mailbox, humanTurnSeconds: 1);

  Future<String> signIn(String email) async {
    await game().requestSignIn(email);
    return (await game().followSignInLink(mailbox.lastLinkFor(email)!))!;
  }

  /// Four signed-in players at a new match, the opener first.
  Future<(String, List<Player>)> fullTable() async {
    final table = (await game().openHumanRanked(
      await signIn('ann@example.com'),
    ))!;
    final players = [table.player];
    for (final name in ['ben', 'cat', 'dan']) {
      players.add(
        (await game().joinHumanRanked(
          await signIn('$name@example.com'),
          table.code,
        ))!,
      );
    }
    return (table.code, players);
  }

  group('the turn clock in a human ranked match', () {
    test('the player to act is timed', () async {
      // Given
      final (_, players) = await fullTable();
      final actor = players.firstWhere((p) => p.isToAct);

      // Then
      await actor.seesTurnClock(
        (clock) => clock?.seat == actor.seat,
        what: 'their own decision timed',
      );
    });

    test('a player who does not move in time ends the match, and everyone '
        'is told', () async {
      // Given
      final (_, players) = await fullTable();
      final actor = players.firstWhere((p) => p.isToAct);

      // When: the actor lets the clock run out
      await Future<void>.delayed(const Duration(milliseconds: 1500));

      // Then
      await players.firstWhere((p) => p != actor).isToldTheMatchEnded();
      final ann = await signIn('ann@example.com');
      expect(await game().myCurrentHumanRanked(ann), isNull);
    });

    test('while the match is paused, nobody\'s time runs out', () async {
      // Given
      final (code, players) = await fullTable();
      final actor = players.firstWhere((p) => p.isToAct);
      final away = players.firstWhere((p) => p != actor);

      // When: paused for longer than a turn
      await away.dropsConnection();
      await Future<void>.delayed(const Duration(milliseconds: 1500));

      // Then
      final ann = await signIn('ann@example.com');
      expect(await game().myCurrentHumanRanked(ann), code);
    });
  });
}
