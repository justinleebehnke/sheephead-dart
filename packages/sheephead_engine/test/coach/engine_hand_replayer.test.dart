import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

void main() {
  const replayer = EngineHandReplayer(EngineFactory(), AiFactory());
  final config = GameConfig.daily();
  const seat = 1;
  const seed = 11;
  final aiLine = replayer.replay(config, seed, seat, const []);

  test('with no moves of their own, the player\'s seat is played as the AI '
      'would, every decision matching it', () {
    // Then
    expect(aiLine.decisions, isNotEmpty);
    expect(aiLine.decisions.map((d) => d.isAsAi), everyElement(isTrue));
  });

  test('replaying the AI\'s own moves scores what the AI scored', () {
    // When
    final replayed = replayer.replay(config, seed, seat, [
      for (final d in aiLine.decisions) d.played,
    ]);

    // Then
    expect(replayed.points, aiLine.points);
    expect(replayed.decisions.map((d) => d.isAsAi), everyElement(isTrue));
  });

  test('a move the AI would not make is played, and noted as leaving its '
      'line, beside the AI\'s choice and the adviser\'s reasons', () {
    // Given: seat 1 decides first whether to pick
    final first = aiLine.decisions.first.aiChoice;
    final other = first is PickCommandDto
        ? const PassCommandDto(PlayerId(seat)) as CommandDto
        : const PickCommandDto(PlayerId(seat));

    // When
    final replayed = replayer.replay(config, seed, seat, [other]);

    // Then
    final decision = replayed.decisions.first;
    expect(decision.isAsAi, isFalse);
    expect(decision.played, same(other));
    expect(decision.aiChoice.runtimeType, first.runtimeType);
    expect(decision.summary, isNotEmpty);
  });

  test('switching to the AI at the first decision plays the AI\'s line', () {
    // Given
    final first = aiLine.decisions.first.aiChoice;
    final other = first is PickCommandDto
        ? const PassCommandDto(PlayerId(seat)) as CommandDto
        : const PickCommandDto(PlayerId(seat));

    // When
    final switched = replayer.replay(config, seed, seat, [other], switchAt: 0);

    // Then
    expect(switched.points, aiLine.points);
  });

  test('the same moves always replay the same way', () {
    // When
    final again = replayer.replay(config, seed, seat, const []);

    // Then
    expect(again.points, aiLine.points);
    expect(again.decisions.length, aiLine.decisions.length);
  });

  test('a move the AI chose is matched even as a different object', () {
    // Given: the same card, rebuilt
    final plays = [
      for (final d in aiLine.decisions)
        if (d.played case PlayCardCommandDto(:final playerId, :final card))
          PlayCardCommandDto(
            playerId: playerId,
            card: Card(card.suit, card.rank),
          )
        else
          d.played,
    ];

    // When
    final replayed = replayer.replay(config, seed, seat, plays);

    // Then
    expect(replayed.decisions.map((d) => d.isAsAi), everyElement(isTrue));
  });

  test('the player\'s score is their own seat\'s, as the day\'s analysis '
      'found it', () {
    // When: seed 104 from seat 1, where the AI passes and scores -1
    final line = replayer.replay(config, 104, seat, const []);

    // Then
    expect(line.points, -1);
  });

  test('a pass the AI would make is matched', () {
    // Given: seed 104, where the AI passes
    final line = replayer.replay(config, 104, seat, const []);

    // When
    final replayed = replayer.replay(config, 104, seat, [
      for (final d in line.decisions) d.played,
    ]);

    // Then
    expect(line.decisions.first.aiChoice, isA<PassCommandDto>());
    expect(replayed.decisions.map((d) => d.isAsAi), everyElement(isTrue));
  });

  test('a pick decision offers picking and passing', () {
    // Then
    expect(aiLine.decisions.first.options.map((o) => o.runtimeType).toSet(), {
      PickCommandDto,
      PassCommandDto,
    });
  });

  test('a card decision offers each card the player may play, the AI\'s '
      'among them', () {
    // Given
    final play = aiLine.decisions.lastWhere(
      (d) => d.aiChoice is PlayCardCommandDto,
    );

    // Then
    expect(play.options, everyElement(isA<PlayCardCommandDto>()));
    expect(
      play.options.map((o) => (o as PlayCardCommandDto).card),
      contains((play.aiChoice as PlayCardCommandDto).card),
    );
  });

  test('a bury decision offers every pair of cards, each with and without '
      'a chop where a chop is allowed', () {
    // Given: a seed where seat 1 picks and buries
    final picked = [
      for (var s = 1; s < 60; s++) replayer.replay(config, s, seat, const []),
    ].firstWhere((l) => l.decisions.any((d) => d.aiChoice is BuryCommandDto));
    final bury = picked.decisions.firstWhere(
      (d) => d.aiChoice is BuryCommandDto,
    );

    // Then: 8 cards make 28 pairs; chop doubles them unless not allowed
    expect(bury.options, everyElement(isA<BuryCommandDto>()));
    expect(bury.options.length, anyOf(28, 56));
  });

  test('playing a card equal to the AI\'s counts as playing the AI\'s '
      'card', () {
    // Given: at decision 6 the AI leads the Q♦, and the Q♠ is equal.
    final moves = [
      for (final d in aiLine.decisions.take(6)) d.played,
      const PlayCardCommandDto(
        playerId: PlayerId(seat),
        card: Card(Suit.spades, Rank.queen),
      ),
    ];

    // When
    final replayed = replayer.replay(config, seed, seat, moves);

    // Then
    expect(
      (replayed.decisions[6].aiChoice as PlayCardCommandDto).card,
      const Card(Suit.diamonds, Rank.queen),
    );
    expect(replayed.decisions[6].isAsAi, isTrue);
  });
}
