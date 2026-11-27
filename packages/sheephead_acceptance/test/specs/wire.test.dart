import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

/// Every card code that appears anywhere in a raw message.
Set<String> cardsIn(String raw) {
  final found = <String>{};
  void walk(Object? node) {
    switch (node) {
      case final String text
          when RegExp(r'^(10|[789JQKA])[CDHS]$').hasMatch(text):
        found.add(text);
      case final List<Object?> list:
        list.forEach(walk);
      case final Map<String, Object?> map:
        map.values.forEach(walk);
    }
  }

  walk(jsonDecode(raw));
  return found;
}

void main() {
  final game = useServer();

  group('hidden information on the wire', () {
    test('before any card is played, a player is sent no card but their '
        'own', () async {
      final table = await game().createTable(deal: stackedDeal);
      final [alice, bob, carol, dave] = await table.seatFourPlayers();
      await bob.picks();
      await bob.buries('AC AS');
      await table.everyoneDeclinesTheSteal();

      final dealt = {
        alice: {'9C', 'KC', '9S', 'KS', '9H', 'KH'},
        bob: {'QC', '7D', 'QS', 'QH', 'AC', 'AS', '9D', '8D'},
        carol: {'JD', 'QD', 'JC', '10C', '10S', '10H'},
        dave: {'JS', 'JH', 'AD', '10D', 'KD', 'AH'},
      };
      for (final MapEntry(key: player, value: own) in dealt.entries) {
        for (final raw in player.connection.raw) {
          expect(
            cardsIn(raw).difference(own),
            isEmpty,
            reason: '${player.name} was sent: $raw',
          );
        }
      }
    });

    test('the bury is never sent to anyone but the picker', () async {
      final table = await game().createTable(deal: stackedDeal);
      final [alice, bob, carol, dave] = await table.seatFourPlayers();
      await bob.picks();
      await bob.buries('AC AS');
      await table.everyoneDeclinesTheSteal();
      await table.playOutTheHand();
      await alice.sees((v) => v.phase is HandResultPhaseViewDto);

      for (final player in [alice, carol, dave]) {
        await player.sees((v) => v.phase is HandResultPhaseViewDto);
        // Only this hand: the next deal follows at once, and may
        // legitimately hand anyone an ace.
        final raw = player.connection.raw;
        final end = raw.indexWhere((m) => m.contains('"handResult"'));
        final thisHand = raw.take(end + 1).expand(cardsIn).toSet();
        expect(thisHand.intersection({'AC', 'AS'}), isEmpty);
      }
    });

    test('a player cannot act in another player\'s seat', () async {
      final table = await game().createTable(deal: stackedDeal);
      final [_, bob, carol, _] = await table.seatFourPlayers();

      // A command names no player: the seat comes from the connection.
      final id = carol.connection.sendCommand({'type': 'pick', 'playerId': 1});
      final reply = await waitFor(
        carol.connection.changes,
        () => carol.connection.messages
            .where((m) => m['type'] == 'result' && m['id'] == id)
            .firstOrNull,
        describe: () => 'Carol got no answer.',
      );

      expect(reply['type'], 'result');
      expect((reply['result']! as Map)['type'], 'rejected');
      expect(bob.isToAct, isTrue);
    });
  });

  group('rejections', () {
    test(
      'go back to the player who sent the command, with the reason',
      () async {
        final table = await game().createTable(deal: stackedDeal);
        final [_, _, carol, _] = await table.seatFourPlayers();

        final result = await carol.passes();

        expect((result as Rejected).reason, 'Not your turn to pick or pass');
      },
    );

    test('are sent to nobody else', () async {
      final table = await game().createTable(deal: stackedDeal);
      final [alice, bob, carol, dave] = await table.seatFourPlayers();

      await carol.passes();
      await bob.passes();
      await carol.isShown((v) => v.isMyTurnToAct);

      for (final player in [alice, bob, dave]) {
        final results = player.connection.messages.where(
          (m) => m['type'] == 'result',
        );
        final ownCommands = player == bob ? 1 : 0;
        expect(results, hasLength(ownCommands), reason: player.name);
      }
    });

    test('leave the game unchanged', () async {
      final table = await game().createTable(deal: stackedDeal);
      final [_, bob, carol, _] = await table.seatFourPlayers();

      await carol.plays('JD');

      expect(bob.isToAct, isTrue);
      expect(bob.latestView!.phase, isA<PickPhaseViewDto>());
    });
  });

  test(
    'every player is shown every state of the hand, in the same order',
    () async {
      final table = await game().createTable(deal: stackedDeal);
      final players = await table.seatFourPlayers();
      final [alice, bob, ..._] = players;
      await bob.picks();
      await bob.buries('AC AS');
      await table.everyoneDeclinesTheSteal();
      await table.playOutTheHand();
      for (final player in players) {
        await player.sees((v) => v.phase is HandResultPhaseViewDto);
        // The next deal follows the result straight away.
        await player.isShown((v) => v.phase is PickPhaseViewDto);
      }

      final sequence = alice.phaseNames;
      for (final player in players) {
        expect(player.phaseNames, sequence, reason: player.name);
      }
      expect(sequence.where((p) => p == 'TrickResult'), hasLength(6));
      expect(sequence.where((p) => p == 'HandResult'), hasLength(1));
    },
  );
}
