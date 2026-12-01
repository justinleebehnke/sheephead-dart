import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';
import 'support/stacked_shuffler.dart';
import 'support/table.dart';

/// Five seats. Seat 0 deals and sits; seats 1 to 4 are dealt in seat order:
/// seat 2 holds the top trump, seat 3 the J♦.
const _deal = strongSeatOneDeal;

void main() {
  late Table table;

  setUp(
    () => table = Table.dealt([
      _deal,
    ], config: GameConfig.spitzer4(seatCount: 5, roundsPerGame: 1)),
  );

  group('the deal', () {
    test('the dealer is dealt nothing; the four others six each', () {
      final hands = table.view(0).revealed!.hands;
      expect([for (final h in hands) h.cards.length], [0, 6, 6, 6, 6]);
    });

    test('the player on the dealer\'s left is first to pick', () {
      expect(table.acting, 1);
    });

    test('a player sees the three others in the hand, and who sits out', () {
      final view = table.view(2);
      expect(view.opponents.map((o) => o.id.value), [3, 4, 1]);
      expect(view.opponents.map((o) => o.seat), [
        RelativeSeat.left,
        RelativeSeat.across,
        RelativeSeat.right,
      ]);
      expect(view.sittingOutId, PlayerId(0));
    });

    test(
      'the sitting dealer sees every hand and the blind, and never acts',
      () {
        final view = table.view(0);
        expect(view.isISittingOut, isTrue);
        expect(view.isMyTurnToAct, isFalse);
        expect(
          view.revealed!.hands.where((h) => h.cards.isNotEmpty),
          hasLength(4),
        );
        expect(view.revealed!.blind, cards('9D 8D'));
      },
    );

    test('a player\'s view carries no hidden cards', () {
      expect(table.view(2).revealed, isNull);
    });
  });

  group('picking', () {
    test('passes go round the four players, skipping the dealer', () {
      table.pass(1);
      table.pass(2);
      table.pass(3);
      expect(table.acting, 4, reason: 'the dealer\'s right picks last');
    });

    test('when the four pass, the same dealer redeals', () {
      table.everyonePasses();
      expect(table.view(0).isISittingOut, isTrue);
      expect(table.view(1).sittingOutId, PlayerId(0));
    });
  });

  group('a whole hand', () {
    setUp(() {
      table.pass(1);
      table.pick(2);
      table.bury(2, cards('AC AS'));
      table.declineAllSteals();
      table.playOutHand();
    });

    test('the sitting dealer neither wins nor pays', () {
      final result = table.snapshots
          .map((s) => s.phase)
          .whereType<HandResultPhaseViewDto>()
          .first;
      final points = {for (final r in result.results) r.id.value: r.handPoints};
      expect(points[0], 0);
      expect(points.values.fold(0, (a, b) => a + b), 0);
      expect(points.length, 5);
    });

    test('the deal passes left, and the new dealer sits', () {
      expect(table.view(1).isISittingOut, isTrue);
      expect(table.view(0).isISittingOut, isFalse);
      expect(table.view(0).hand, hasLength(6));
      expect(table.acting, 2);
    });
  });

  test('a round is one deal per seat: five hands', () {
    for (var hand = 0; hand < 5; hand++) {
      expect(table.phase, isNot(isA<GameResultPhaseViewDto>()));
      table.playWholeHand();
    }
    expect(table.view(0).phase, isA<GameResultPhaseViewDto>());
  });

  test('a K♦ cut — the last card dealt, to the dealer\'s right — starts a '
      'round of five doubles hands', () {
    final cutTable = Table.dealt([
      '9C KC 9S KS 9H KH '
          'QC 7D QS QH AC AS '
          'JD QD JC 10C 10S 10H '
          'JS JH AD 10D AH KD '
          '9D 8D',
    ], config: GameConfig.spitzer4(seatCount: 5));
    final view = cutTable.view(1);
    expect(view.isDoublesHand, isTrue);
    expect(view.queuedDoublesHands, 4);
  });

  test('computer players play a whole five-seat game to its end', () {
    // Given
    final config = GameConfig.spitzer4(seatCount: 5, roundsPerGame: 2);
    const engines = EngineFactory();
    const ais = AiFactory();
    final session = engines.createSession(config, engines.createShuffler(3));
    final players = [
      for (var seat = 0; seat < 5; seat++)
        ais.createPlayer(
          session,
          PlayerId(seat),
          ais.createAi(AiKind.rules, config, seed: seat),
        ),
    ];
    players.forEach(session.addObserver);

    // When
    for (final player in players) {
      player.onChanged();
    }

    // Then
    final end = session.viewFor(const PlayerId(0)).phase;
    expect(end, isA<GameResultPhaseViewDto>());
    final standings = (end as GameResultPhaseViewDto).standings;
    expect(standings, hasLength(5));
    expect(standings.map((s) => s.runningTotal).fold(0, (a, b) => a + b), 0);
  });
}
