import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

/// Plays a whole game, the rules AI in every seat, and hands back its
/// record.
RecordingSession _played(GameConfig config, {int seed = 5, int? keep}) {
  const engines = EngineFactory();
  const ais = AiFactory();
  final session = RecordingSession(
    engines.createSession(config, engines.createShuffler(seed)),
    keep: keep,
  );
  final players = [
    for (var i = 0; i < config.seatCount; i++)
      ais.createPlayer(
        session,
        PlayerId(i),
        ais.createAi(AiKind.rules, config, seed: seed + i),
      ),
  ];
  players.forEach(session.addObserver);
  for (final p in players) {
    p.onChanged();
  }
  return session;
}

/// Everyone passes the first hand.
RecordingSession _passedOut(GameConfig config) {
  const engines = EngineFactory();
  final session = RecordingSession(
    engines.createSession(config, engines.createShuffler(5)),
  );
  for (var i = 0; i < 4; i++) {
    final acting = session.spectatorView().revealed!.actingId!;
    session.submit(PassCommandDto(acting));
  }
  return session;
}

void main() {
  final config = GameConfig.spitzer4(roundsPerGame: 1);
  final autoPlayed = GameConfig.spitzer4(
    roundsPerGame: 1,
    isLastTrickAutoPlayed: true,
    isAutoLayDown: true,
  );
  HandReviewDto review(GameConfig config, HandRecordDto hand) =>
      const HandReviewerFactory(AiFactory()).create(config).review(hand);

  test('nothing can be reviewed before a hand is over', () {
    // Given
    const engines = EngineFactory();
    final session = RecordingSession(
      engines.createSession(config, engines.createShuffler(5)),
    );

    // Then
    expect(session.finishedHands, isEmpty);
  });

  test('every hand of a game can be reviewed, the last one too', () {
    expect(_played(config).finishedHands, hasLength(4));
    expect(_played(GameConfig.daily()).finishedHands, hasLength(1));
  });

  test('a finished hand is found by its deal number; the one being played '
      'is not', () {
    // When: the first hand is passed out and redealt
    final session = _passedOut(config);

    // Then
    expect(session.spectatorView().dealNumber, 2);
    expect(session.viewFor(const PlayerId(0)).dealNumber, 2);
    expect(session.finishedHand(1)!.number, 1);
    expect(session.finishedHand(2), isNull);
  });

  test('asked to keep only the latest hands, it forgets the older ones', () {
    // When
    final session = _played(config, keep: 2);

    // Then
    expect(session.finishedHands.map((h) => h.number), [3, 4]);
    expect(session.finishedHand(1), isNull);
  });

  test('a review starts at the deal: six cards each, the blind down and '
      'nothing played', () {
    // When
    final first = review(
      config,
      _played(config).finishedHands.first,
    ).steps.first;

    // Then
    expect(first.move, isNull);
    expect(first.hands.map((h) => h.cards.length), everyElement(6));
    expect(first.blind, hasLength(2));
    expect(first.trick, isEmpty);
    expect(first.trickNumber, 0);
    expect(first.dealerId, isNotNull);
    expect(first.pickerId, isNull);
  });

  test('every decision is a step of its own, with what the AI would do and '
      'why', () {
    for (final hand in _played(config).finishedHands) {
      // When
      final moves = review(config, hand).steps.where((s) => s.move != null);

      // Then: an AI table never leaves the AI's line
      expect(moves.where((s) => s.move is PlayCardCommandDto), hasLength(24));
      expect(moves.map((s) => s.aiChoice), everyElement(isNotNull));
      expect(moves.map((s) => s.reasons), everyElement(isNotEmpty));
      expect(moves.map((s) => s.isAsAi), everyElement(isTrue));
    }
  });

  test('a choice the AI would not make is noted as leaving its line', () {
    // Given: the AI picks this hand from the first seat that may
    final passes = GameConfig.spitzer4(
      roundsPerGame: 1,
      allPass: AllPassRule.redeal,
    );
    final steps = [
      for (final hand in _passedOut(passes).finishedHands)
        ...review(passes, hand).steps,
    ];

    // Then
    final other = steps.firstWhere((s) => s.aiChoice is PickCommandDto);
    expect(other.move, isA<PassCommandDto>());
    expect(other.isAsAi, isFalse);
  });

  test('all four cards of each trick are shown in the order played, with who '
      'took it', () {
    for (final (rules, count) in [(config, 24), (autoPlayed, 0)]) {
      for (final hand in _played(rules).finishedHands) {
        // When
        final steps = review(rules, hand).steps;
        final taken = steps.where((s) => s.trickWinnerId != null).toList();

        // Then
        expect(taken.map((s) => s.trickNumber), [1, 2, 3, 4, 5, 6]);
        expect({
          for (final s in taken) ...s.trick.map((p) => p.card),
        }, hasLength(24));
        for (final (i, s) in taken.indexed) {
          final order = [for (final p in s.trick) p.playerId.value];
          expect(order, [for (var k = 0; k < 4; k++) (order.first + k) % 4]);
          if (i > 0) {
            expect(s.trick.first.playerId, taken[i - 1].trickWinnerId);
          }
        }
        if (count > 0) {
          expect(
            steps.where((s) => s.move is PlayCardCommandDto),
            hasLength(count),
          );
        }
      }
    }
  });

  test('a card leaves its hand as it reaches the table', () {
    // Given
    final steps = review(config, _played(config).finishedHands.first).steps;

    // Then
    for (final s in steps) {
      final move = s.move;
      if (move is! PlayCardCommandDto) continue;
      final hand = s.hands.firstWhere((h) => h.playerId == move.playerId);
      expect(hand.cards, isNot(contains(move.card)));
      expect(s.trick.last.card, move.card);
      expect(s.trick.last.playerId, move.playerId);
    }
  });

  test('the bury, the picker and the partner are open from when they are '
      'settled, and the last step is the score', () {
    // When
    final steps = review(config, _played(config).finishedHands.first).steps;

    // Then
    final bury = steps.firstWhere((s) => s.move is BuryCommandDto);
    expect(bury.buried, (bury.move! as BuryCommandDto).cards);
    expect(bury.pickerId, const PlayerId(1));
    expect(steps.last.results, hasLength(4));
    expect(steps.last.buried, hasLength(2));
    expect(steps.take(steps.length - 1).map((s) => s.results).toSet(), {
      isEmpty,
    });
  });

  test('a hand everyone passed can be reviewed, and the redeal is a hand of '
      'its own', () {
    // When
    final hands = _passedOut(config).finishedHands;

    // Then
    expect(hands, hasLength(1));
    final steps = review(config, hands.single).steps;
    expect(steps.where((s) => s.move is PassCommandDto), hasLength(4));
    expect(steps.where((s) => s.trick.isNotEmpty), isEmpty);
  });

  test('a refused move leaves no step', () {
    // Given
    const engines = EngineFactory();
    final session = RecordingSession(
      engines.createSession(config, engines.createShuffler(5)),
    );
    final acting = session.spectatorView().revealed!.actingId!;
    session.submit(PickCommandDto(PlayerId((acting.value + 1) % 4)));
    for (var i = 0; i < 4; i++) {
      session.submit(
        PassCommandDto(session.spectatorView().revealed!.actingId!),
      );
    }

    // Then
    final steps = review(config, session.finishedHands.single).steps;
    expect(steps.where((s) => s.move != null), hasLength(4));
    expect(steps.where((s) => s.move is PickCommandDto), isEmpty);
  });

  test('with five at the table, a hand shows the four who play it', () {
    // Given
    final five = GameConfig.spitzer4(roundsPerGame: 1, seatCount: 5);

    for (final hand in _played(five).finishedHands) {
      // When
      final steps = review(five, hand).steps;

      // Then
      expect(steps.first.hands, hasLength(4));
      expect(
        steps.first.hands.map((h) => h.playerId),
        isNot(contains(steps.first.dealerId)),
      );
      for (final s in steps.where((s) => s.trickWinnerId != null)) {
        expect(s.trick, hasLength(4));
      }
    }
  });
}
