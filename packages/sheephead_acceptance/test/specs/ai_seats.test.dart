import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('empty seats can be filled with AI players', () async {
    final table = await game().createTable(
      deal: stackedDeal,
      aiSeats: {1: AiKind.passive, 2: AiKind.passive, 3: AiKind.passive},
    );

    final response = await game().driver.get('/tables/${table.code}');
    expect(response.status, 200);
    final seats = response.body['seats']! as List<Object?>;
    expect(
      [for (final s in seats) (s! as Map)['kind']],
      [
        'open', 'ai', 'ai', 'ai', //
      ],
    );
  });

  test(
    'AI players act on their own, and a human plays a hand among them',
    () async {
      final table = await game().createTable(
        deal: stackedDeal,
        aiSeats: {1: AiKind.passive, 2: AiKind.passive, 3: AiKind.passive},
      );
      final alice = await table.join('Alice');

      // Passive AIs pass; the dealer is last to decide.
      await alice.isShown(
        (v) => v.isMyTurnToAct && v.phase is PickPhaseViewDto,
        what: 'her turn to pick',
      );
      await alice.picks();
      await alice.buries('9C 9S');
      await alice.isShown((v) => v.phase is TrickPlayPhaseViewDto);

      for (var trick = 0; trick < 6; trick++) {
        await alice.isShown(
          (v) => v.isMyTurnToAct && v.phase is TrickPlayPhaseViewDto,
          what: 'her turn to play',
        );
        await alice.playsAnyLegalCard();
      }

      await alice.sees(
        (v) => v.phase is HandResultPhaseViewDto,
        what: 'the hand result',
      );
    },
  );

  test('a human cannot take an AI seat', () async {
    final table = await game().createTable(
      aiSeats: {0: AiKind.passive, 1: AiKind.passive, 2: AiKind.passive},
    );
    final dave = await table.join('Dave');
    expect(dave.seat, 3);

    final full = await game().driver.post('/tables/${table.code}/seats', {
      'name': 'Eve',
    });
    expect(full.status, 409);
  });
}
