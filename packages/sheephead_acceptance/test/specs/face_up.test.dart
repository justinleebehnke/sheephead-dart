import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('at a face-up table every player sees every hand and the blind, and '
      'still plays', () async {
    final table = await game().createTable(deal: stackedDeal, faceUp: true);
    final [alice, bob, _, _] = await table.seatFourPlayers();

    final view = await alice.sees(
      (v) => v.revealed != null,
      what: 'the table face up',
    );
    expect(view.revealed!.hands[1].cards.first.label, 'Q♣');
    expect(view.revealed!.blind, hasLength(2));
    expect(bob.isToAct, isTrue);
    expect(await bob.picks(), isA<Accepted>());
  });

  test('a table is not face up unless it is set to be', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, ..._] = await table.seatFourPlayers();

    expect(alice.latestView!.revealed, isNull);
  });
}
