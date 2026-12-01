import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

/// Alice deals. Bob, first to pick, holds the six highest trump, so once he
/// takes a trick nothing still out can beat him. Carol holds the J♦.
const _bobHoldsTheTopTrump =
    '9C KC 9S KS 9H KH '
    'QC 7D QS QH QD JC '
    'JD AC 10C 10S 10H AS '
    'JS JH AD 10D KD AH '
    '9D 8D';

void main() {
  final game = useServer();

  /// How many times anyone was asked to play a card this hand.
  int turnsToPlay(List<Player> players) => [
    for (final p in players)
      for (final v in p.views)
        if (v.isMyTurnToAct && v.phase is TrickPlayPhaseViewDto) v,
  ].length;

  Future<List<Player>> bobPicksAndLeads(Table table) async {
    final players = await table.seatFourPlayers();
    final bob = players[1];
    await bob.picks();
    await bob.buries('9D 8D');
    await table.everyoneDeclinesTheSteal();
    await table.playsATrick();
    return players;
  }

  test('a player certain to take every trick lays down: the rest of the '
      'hand plays itself, and everyone is told', () async {
    final table = await game().createTable(deal: _bobHoldsTheTopTrump);
    final players = await bobPicksAndLeads(table);

    for (final player in players) {
      await player.sees(
        (v) =>
            v.phase is TrickResultPhaseViewDto &&
            (v.phase as TrickResultPhaseViewDto).layingDownId?.value == 1,
        what: 'Bob lay down',
      );
      final result = await player.sees(
        (v) => v.phase is HandResultPhaseViewDto,
        what: 'the hand result',
      );
      expect(
        (result.phase as HandResultPhaseViewDto).pickingSideCardPoints,
        120,
      );
    }
    expect(turnsToPlay(players), 4, reason: 'only the first trick is played');
  });

  test('with auto lay down off, the hand is played out by hand', () async {
    final table = await game().createTable(
      deal: _bobHoldsTheTopTrump,
      autoLayDown: false,
      autoLastTrick: false,
    );
    final players = await bobPicksAndLeads(table);
    await table.playOutTheHand();

    expect(turnsToPlay(players), 24);
  });

  test(
    'the last trick plays itself: one card each, nothing to decide',
    () async {
      final table = await game().createTable(
        deal: stackedDeal,
        autoLayDown: false,
      );
      final players = await table.seatFourPlayers();
      await table.passUntil(players[1]);
      await players[1].picks();
      await players[1].buries('AC AS');
      await table.everyoneDeclinesTheSteal();
      await table.playOutTheHand();

      await players[0].sees(
        (v) => v.phase is HandResultPhaseViewDto,
        what: 'the hand result',
      );
      expect(turnsToPlay(players), 20);
    },
  );
}
