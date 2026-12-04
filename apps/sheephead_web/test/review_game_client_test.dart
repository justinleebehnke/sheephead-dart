import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/review_game_client.dart';

void main() {
  const engines = EngineFactory();
  const ais = AiFactory();
  final config = GameConfig.daily();
  const seed = 104, seat = 1;
  final aiLine = const EngineHandReplayer(
    engines,
    ais,
  ).replay(config, seed, seat, const []);
  // Seed 104 from seat 1: the AI passes, then plays its cards.
  final decision = aiLine.decisions.indexWhere(
    (d) => d.aiChoice is PlayCardCommandDto,
  );

  ReviewGameClient start(int at) {
    final session = engines.createSession(config, engines.createShuffler(seed));
    final others = [
      for (var i = 0; i < config.seatCount; i++)
        if (i != seat)
          ais.createPlayer(
            session,
            PlayerId(i),
            ais.createAi(AiKind.rules, config, seed: seed + i),
          ),
    ];
    others.forEach(session.addObserver);
    final client = ReviewGameClient(
      session,
      const PlayerId(seat),
      ais.createAi(AiKind.rules, config, seed: seed + seat),
      at,
    );
    for (final o in others) {
      o.onChanged();
    }
    client.onChanged();
    return client;
  }

  test('the AI makes the seat\'s choices up to the scenario\'s decision, '
      'where it is the reviewer\'s turn, as it was the AI\'s', () {
    // When
    final client = start(decision);

    // Then
    final view = client.view;
    expect(view.isMyTurnToAct, isTrue);
    final phase = view.phase as TrickPlayPhaseViewDto;
    expect(
      phase.legalCards,
      contains(
        (aiLine.decisions[decision].aiChoice as PlayCardCommandDto).card,
      ),
    );
  });

  test('the reviewer\'s choice is caught, not played: the game stays at the '
      'decision', () async {
    // Given
    final client = start(decision);
    final card = (client.view.phase as TrickPlayPhaseViewDto).legalCards.last;
    final choice = PlayCardCommandDto(
      playerId: const PlayerId(seat),
      card: card,
    );

    // When
    final result = await client.submit(choice);

    // Then
    expect(result, isA<Accepted>());
    expect(await client.decided, same(choice));
    expect(client.view.hand, contains(card));
  });

  test('once the reviewer has chosen, another choice is refused', () async {
    // Given
    final client = start(decision);
    final legal = (client.view.phase as TrickPlayPhaseViewDto).legalCards;
    await client.submit(
      PlayCardCommandDto(playerId: const PlayerId(seat), card: legal.first),
    );

    // When
    final again = await client.submit(
      PlayCardCommandDto(playerId: const PlayerId(seat), card: legal.last),
    );

    // Then
    expect(again, isA<Rejected>());
  });

  test('the first decision may be the scenario\'s: the seat waits for the '
      'reviewer from the start', () {
    // When
    final client = start(0);

    // Then
    expect(client.view.isMyTurnToAct, isTrue);
    expect(client.view.phase, isA<PickPhaseViewDto>());
  });
}
