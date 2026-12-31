import 'package:test/test.dart';

import '../support/harness.dart';

const _admin = 'maintainer-secret';

void main() {
  final mailbox = Mailbox();
  final clock = TestClock(DateTime.utc(2027, 1, 10, 12));
  final game = useServer(adminToken: _admin, mailer: mailbox, clock: clock);

  setUp(() => clock.time = DateTime.utc(2027, 1, 10, 12));

  Future<String> signIn(String email, String name) async {
    await game().requestSignIn(email);
    final session = (await game().followSignInLink(
      mailbox.lastLinkFor(email)!,
    ))!;
    await game().chooseName(session, name);
    return session;
  }

  Future<bool> createJanuary() => game().createTournament(
    _admin,
    id: '2027-01',
    name: 'January tournament',
    startsAt: DateTime.utc(2027, 1, 9),
    endsAt: DateTime.utc(2027, 2),
  );

  group('a tournament', () {
    test('the maintainer creates one: 20 rounds, 80 hands, open to every '
        'signed-in player', () async {
      // Given
      final session = await signIn('ann@example.com', 'Ann');

      // When
      final taken = await createJanuary();

      // Then
      final mine = (await game().myTournament(session))!;
      expect(taken, isTrue);
      expect(
        (mine.name, mine.isOpen, mine.length, mine.played, mine.points),
        ('January tournament', true, 80, 0, 0),
      );
    });

    test('no one else can create one', () async {
      // When
      final taken = await game().createTournament(
        'guess',
        id: 'x',
        name: 'Mine',
        startsAt: DateTime.utc(2027, 1, 9),
        endsAt: DateTime.utc(2027, 2),
      );

      // Then
      expect(taken, isFalse);
    });

    test('everyone is dealt the same hand, in the same seat', () async {
      // Given
      await createJanuary();
      final ann = await signIn('ann@example.com', 'Ann');
      final bob = await signIn('bob@example.com', 'Bob');

      // When
      final annHand = (await game().playTournament(ann))!;
      final bobHand = (await game().playTournament(bob))!;

      // Then
      expect(annHand.player.seat, bobHand.player.seat);
      expect(annHand.player.latestView!.hand, bobHand.player.latestView!.hand);
    });

    test('a finished hand counts its points and leads on to the next, one '
        'seat round', () async {
      // Given
      await createJanuary();
      final ann = await signIn('ann@example.com', 'Ann');
      final first = (await game().playTournament(ann))!;

      // When
      await first.letTheComputerPlayItOut();

      // Then
      final next = (await game().playTournament(ann))!;
      expect((next.number, next.player.seat), (2, (first.player.seat + 1) % 4));
      expect((await game().myTournament(ann))!.played, 1);
    });

    test('the standings show everyone who has entered, by name, and our '
        'AIs, which have played every hand', () async {
      // Given
      await createJanuary();
      final ann = await signIn('ann@example.com', 'Ann');
      final bob = await signIn('bob@example.com', 'Bob');
      await (await game().playTournament(ann))!.letTheComputerPlayItOut();
      await (await game().playTournament(bob))!.letTheComputerPlayItOut();

      // When
      final rows = (await game().tournamentStandings(ann))!;

      // Then
      expect(rows.map((r) => (r.$2, r.$3, r.$5)).toSet(), {
        ('Ann', 1, true),
        ('Bob', 1, false),
        ('Our AI', 80, false),
        ('Our strongest AI', 80, false),
      });
    });

    test('after the deadline no new hand is dealt', () async {
      // Given
      await createJanuary();
      final ann = await signIn('ann@example.com', 'Ann');
      clock.time = DateTime.utc(2027, 2, 1, 1);

      // Then
      expect(await game().playTournament(ann), isNull);
      expect((await game().myTournament(ann))!.isOpen, isFalse);
    });

    test('someone not signed in cannot play or see it', () async {
      // Given
      await createJanuary();

      // Then
      expect(await game().myTournament('nope'), isNull);
      expect(await game().playTournament('nope'), isNull);
      expect(await game().tournamentStandings('nope'), isNull);
    });
  });
}
