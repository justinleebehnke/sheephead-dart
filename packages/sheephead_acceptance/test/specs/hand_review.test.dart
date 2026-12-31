import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

const _admin = 'maintainer-secret';

const _day = {
  'date': '2027-01-10',
  'aiVersion': 'v23',
  'hands': [
    {'seed': 100, 'seat': 2, 'best': 18, 'ai': 9, 'novice': -13.5},
    {'seed': 101, 'seat': 3, 'best': 18, 'ai': 9, 'novice': -13.5},
  ],
};

void main() {
  final mailbox = Mailbox();
  final clock = TestClock(DateTime.utc(2027, 1, 10, 18));
  final game = useServer(adminToken: _admin, mailer: mailbox, clock: clock);

  Future<String> signIn(String email) async {
    await game().requestSignIn(email);
    return (await game().followSignInLink(mailbox.lastLinkFor(email)!))!;
  }

  void isTheWholeHand(HandReviewDto? review) {
    final steps = review!.steps;
    expect(steps.first.hands.map((h) => h.cards.length), everyElement(6));
    expect(steps.first.move, isNull);
    final decisions = steps.where((s) => s.move != null);
    expect(decisions, isNotEmpty);
    expect(decisions.map((s) => s.aiChoice), everyElement(isNotNull));
    expect(decisions.map((s) => s.reasons), everyElement(isNotEmpty));
    expect(steps.last.results, hasLength(4));
  }

  test('a finished hand is reviewed from the deal, every card open, with the '
      'AI\'s word on every decision', () async {
    // Given
    final table = await game().createTable(
      rounds: 1,
      seed: 7,
      aiSeats: {1: AiKind.rules, 2: AiKind.rules, 3: AiKind.rules},
    );
    final alice = await table.join('Alice');

    // When
    await alice.letsTheComputerPlay();
    await alice.sees(
      (v) => v.phase is GameResultPhaseViewDto,
      what: 'the final standings',
    );

    // Then
    isTheWholeHand(await alice.reviewsHand(4));
    isTheWholeHand(await alice.reviewsHand(3));
  });

  test(
    'the hand being played can\'t be reviewed: its cards are secret',
    () async {
      // Given
      final table = await game().createTable(
        rounds: 1,
        seed: 7,
        aiSeats: {1: AiKind.rules, 2: AiKind.rules, 3: AiKind.rules},
      );
      final alice = await table.join('Alice');
      final view = await alice.sees((_) => true);

      // Then
      expect(view.dealNumber, 1);
      expect(await alice.reviewsHand(1), isNull);
      expect(await alice.reviewsHand(2), isNull);
    },
  );

  test('only someone at the table can review its hands', () async {
    // Given
    final table = await game().createTable(
      rounds: 1,
      seed: 7,
      aiSeats: {1: AiKind.rules, 2: AiKind.rules, 3: AiKind.rules},
    );
    final alice = await table.join('Alice');
    await alice.letsTheComputerPlay();
    await alice.sees((v) => v.phase is GameResultPhaseViewDto);

    // Then
    expect(await game().reviewHand(table.code, 1, token: 'guess'), isNull);
  });

  test('a daily hand can be reviewed once it is over', () async {
    // Given
    await game().uploadDay(_admin, _day);
    final session = await signIn('ann@example.com');
    final hand = (await game().playToday(session))!;

    // When
    await hand.letTheComputerPlayItOut();

    // Then
    isTheWholeHand(await hand.player.reviewsHand(1));
  });

  test('a tournament hand can be reviewed once it is over', () async {
    // Given
    await game().createTournament(
      _admin,
      id: '2027-01',
      name: 'January tournament',
      startsAt: DateTime.utc(2027, 1, 9),
      endsAt: DateTime.utc(2027, 2),
    );
    final session = await signIn('bob@example.com');
    final hand = (await game().playTournament(session))!;

    // When
    await hand.letTheComputerPlayItOut();

    // Then
    isTheWholeHand(
      await hand.player.reviewsHand(hand.player.latestView!.dealNumber),
    );
  });
}
