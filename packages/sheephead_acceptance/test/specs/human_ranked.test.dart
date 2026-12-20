import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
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

  group('a human ranked match', () {
    test('a signed-in player opens one and is seated; every other seat '
        'waits for a person, never the computer', () async {
      // Given
      final session = await signIn('ann@example.com');

      // When
      final table = (await game().openHumanRanked(session))!;

      // Then
      final seats = await table.player.seesSeats((s) => s.length == 4);
      expect(seats.map((s) => s.kind), [
        TableSeatKind.human,
        TableSeatKind.open,
        TableSeatKind.open,
        TableSeatKind.open,
      ]);
    });

    test('friends signed in join by the table\'s code, each in the next '
        'seat', () async {
      // Given
      final table = (await game().openHumanRanked(
        await signIn('ann@example.com'),
      ))!;

      // When
      final ben = await game().joinHumanRanked(
        await signIn('ben@example.com'),
        table.code,
      );

      // Then
      expect(ben!.seat, 1);
    });

    test('play begins only once every seat holds a person', () async {
      // Given
      final table = (await game().openHumanRanked(
        await signIn('ann@example.com'),
      ))!;
      final players = [table.player];

      // When
      for (final name in ['ben', 'cat', 'dan']) {
        players.add(
          (await game().joinHumanRanked(
            await signIn('$name@example.com'),
            table.code,
          ))!,
        );
      }

      // Then
      final first = players.firstWhere((p) => p.isToAct);
      expect(await first.passes(), isA<Accepted>());
    });

    test('until then nobody can play', () async {
      // Given
      final table = (await game().openHumanRanked(
        await signIn('ann@example.com'),
      ))!;
      final ben = (await game().joinHumanRanked(
        await signIn('ben@example.com'),
        table.code,
      ))!;

      // When
      final results = [await table.player.passes(), await ben.passes()];

      // Then
      expect(results, everyElement(isA<Rejected>()));
    });

    test('it can be played five-handed', () async {
      // Given
      final session = await signIn('ann@example.com');

      // When
      final table = (await game().openHumanRanked(session, seats: 5))!;

      // Then
      await table.player.seesSeats((s) => s.length == 5, what: 'five seats');
    });

    test('a player who is not signed in cannot join', () async {
      // Given
      final table = (await game().openHumanRanked(
        await signIn('ann@example.com'),
      ))!;

      // When
      final stranger = await game().joinHumanRanked('nobody', table.code);

      // Then
      expect(stranger, isNull);
    });

    test('nobody takes a seat by the ordinary table link without signing '
        'in', () async {
      // Given
      final table = (await game().openHumanRanked(
        await signIn('ann@example.com'),
      ))!;

      // When
      final isSeated = await game().takesASeatAnonymously(table.code);

      // Then
      expect(isSeated, isFalse);
    });

    test('a player who joins again gets their own seat back', () async {
      // Given
      final ann = await signIn('ann@example.com');
      final table = (await game().openHumanRanked(ann))!;

      // When
      final again = await game().joinHumanRanked(ann, table.code);

      // Then
      expect(again!.seat, table.player.seat);
    });

    test('nobody can put the computer in a seat', () async {
      // Given
      final table = (await game().openHumanRanked(
        await signIn('ann@example.com'),
      ))!;

      // When
      final result = await table.player.seatsAComputerIn(1);

      // Then
      expect(result, isA<Rejected>());
    });

    test('a player cannot hand their seat to the computer', () async {
      // Given
      final table = (await game().openHumanRanked(
        await signIn('ann@example.com'),
      ))!;

      // When
      final result = await table.player.letsTheComputerPlay();

      // Then
      expect(result, isA<Rejected>());
    });

    test('the match is 80 hands, with no counting aids', () async {
      // Given
      final session = await signIn('ann@example.com');

      // When
      final table = (await game().openHumanRanked(session))!;

      // Then
      final view = await table.player.sees((_) => true);
      expect((view.handsRemaining, view.isCountingAidAllowed), (80, false));
    });
  });

  group('coming back to a human ranked match', () {
    test('a player\'s unfinished match is their current one', () async {
      // Given
      final ann = await signIn('ann@example.com');
      final table = (await game().openHumanRanked(ann))!;

      // When
      final current = await game().myCurrentHumanRanked(ann);

      // Then
      expect(current, table.code);
    });

    test('a player who joined a friend\'s match finds it too', () async {
      // Given
      final table = (await game().openHumanRanked(
        await signIn('ann@example.com'),
      ))!;
      final ben = await signIn('ben@example.com');
      await game().joinHumanRanked(ben, table.code);

      // When
      final current = await game().myCurrentHumanRanked(ben);

      // Then
      expect(current, table.code);
    });

    test('a player in no match has none', () async {
      // When
      final current = await game().myCurrentHumanRanked(
        await signIn('ann@example.com'),
      );

      // Then
      expect(current, isNull);
    });
  });

  group('leaving a human ranked match', () {
    test('a player who drops off and stays away ends the match for '
        'everyone', () async {
      // Given
      final (_, players) = await fullTable();

      // When
      await players[1].dropsConnection();
      await Future<void>.delayed(const Duration(milliseconds: 600));

      // Then
      final ann = await signIn('ann@example.com');
      expect(await game().myCurrentHumanRanked(ann), isNull);
    });

    test('once it has ended, nobody can play on', () async {
      // Given: someone other than the player to act leaves
      final (_, players) = await fullTable();
      final actor = players.firstWhere((p) => p.isToAct);
      await players.firstWhere((p) => p != actor).dropsConnection();
      await Future<void>.delayed(const Duration(milliseconds: 600));

      // When
      final result = await actor.passes();

      // Then
      expect(result, isA<Rejected>());
    });

    test(
      'the players still at the table are told the match has ended',
      () async {
        // Given
        final (_, players) = await fullTable();

        // When
        await players[1].dropsConnection();

        // Then
        await players[0].isToldTheMatchEnded();
      },
    );

    test('a player back within the grace plays on', () async {
      // Given
      final (code, players) = await fullTable();
      await players[1].dropsConnection();

      // When
      await players[1].reconnects();
      await Future<void>.delayed(const Duration(milliseconds: 600));

      // Then
      final ann = await signIn('ann@example.com');
      expect(await game().myCurrentHumanRanked(ann), code);
    });

    test('a player waiting for friends to join may close the page', () async {
      // Given
      final ann = await signIn('ann@example.com');
      final table = (await game().openHumanRanked(ann))!;

      // When
      await table.player.dropsConnection();
      await Future<void>.delayed(const Duration(milliseconds: 600));

      // Then
      expect(await game().myCurrentHumanRanked(ann), table.code);
    });
  });

  group('the human rating', () {
    Future<String> named(String email, String name) async {
      final session = await signIn(email);
      await game().chooseName(session, name);
      return session;
    }

    test('before any match a player has no place in the standings', () async {
      // When
      final rows = await game().humanStandings(await signIn('ann@example.com'));

      // Then
      expect(rows, isEmpty);
    });

    test('a match a player left counts: those who stayed rank above the '
        'one who left', () async {
      // Given
      for (final (email, name) in [
        ('ann@example.com', 'Ann'),
        ('ben@example.com', 'Ben'),
        ('cat@example.com', 'Cat'),
        ('dan@example.com', 'Dan'),
      ]) {
        await named(email, name);
      }
      final (_, players) = await fullTable();

      // When: Ben leaves
      await players[1].dropsConnection();
      await Future<void>.delayed(const Duration(milliseconds: 600));

      // Then
      final rows = (await game().humanStandings(
        await signIn('ann@example.com'),
      ))!;
      expect(rows.map((r) => r.name).last, 'Ben');
      expect(rows.map((r) => r.matches).toSet(), {1});
      expect(rows.last.rating, lessThan(1500));
      expect(rows.every((r) => r.isProvisional), isTrue);
    });
  });
}
