import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

class _Imagines implements IDealImaginer {
  _Imagines({this.isStuck = false});
  final bool isStuck;
  int asked = 0;

  @override
  ImaginedDealDto? imagine(HandSoFarDto so) {
    asked++;
    return isStuck ? null : const ImaginedDealDto(hands: [], bury: []);
  }
}

/// Hands the card on to the scorer as the only card of a trick.
class _PlaysOne implements IHandPlayout {
  @override
  List<TakenTrickDto> play(HandSoFarDto so, ImaginedDealDto deal, Card card) =>
      [
        TakenTrickDto(
          plays: [PlayedCardDto(playerId: so.players.first, card: card)],
          winnerId: so.players.first,
          points: 0,
        ),
      ];
}

/// Scores each card by [points], in turn over the deals.
class _Scores implements IPlayoutScorer {
  _Scores(this.points, {this.cardPoints = const {}});
  final Map<String, List<int>> points;
  final Map<String, int> cardPoints;
  final _asked = <String, int>{};

  @override
  PlayoutScoreDto score(
    HandSoFarDto so,
    ImaginedDealDto deal,
    List<TakenTrickDto> tricks,
  ) {
    final name = points.keys.firstWhere(
      (n) => card(n) == tricks.single.plays.single.card,
    );
    final turn = _asked[name] = (_asked[name] ?? -1) + 1;
    return PlayoutScoreDto(
      points: points[name]![turn % points[name]!.length],
      cardPoints: cardPoints[name] ?? 0,
    );
  }
}

class _Notes implements IThoughtWriter {
  ThoughtResultDto? result;
  bool? isHint;

  @override
  AdviceDto write(
    PlayerId player,
    ThoughtResultDto result, {
    required bool isHint,
  }) {
    this.result = result;
    this.isHint = isHint;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: player, card: result.best),
      summary: '',
      reasons: const [],
    );
  }
}

final _so = soFar(trickView(hand: 'QC AS'));

(Thought, _Notes) _thought(
  Map<String, List<int>> points, {
  Map<String, int> cardPoints = const {},
  IDealImaginer? imaginer,
}) {
  final notes = _Notes();
  final thought = Thought(
    _so,
    cards('QC AS'),
    card('QC'),
    imaginer ?? _Imagines(),
    _PlaysOne(),
    _Scores(points, cardPoints: cardPoints),
    notes,
  );
  return (thought, notes);
}

ThoughtResultDto _after(int deals, Thought thought, _Notes notes) {
  for (var i = 0; i < deals * 2; i++) {
    thought.step();
  }
  thought.advice;
  return notes.result!;
}

void main() {
  test('has no advice until every card was tried on one deal', () {
    // Given
    final (thought, _) = _thought({
      'QC': [1],
      'AS': [2],
    });

    // When
    thought.step();

    // Then
    expect((thought.dealsTried, thought.advice), (0, null));
  });

  test('tries every card on the same deal', () {
    // Given
    final imaginer = _Imagines();
    final (thought, _) = _thought({
      'QC': [1],
      'AS': [2],
    }, imaginer: imaginer);

    // When
    thought.step();
    thought.step();

    // Then
    expect((thought.dealsTried, imaginer.asked), (1, 1));
  });

  test('advises the card that did best, compared with the hint', () {
    // Given
    final (thought, notes) = _thought({
      'QC': [1],
      'AS': [3],
    });

    // When
    final result = _after(20, thought, notes);

    // Then
    expect(result.best, card('AS'));
    expect(result.rival, card('QC'));
    expect(result.pointsAhead, closeTo(2, 1e-9));
    expect((result.isClose, notes.isHint), (false, false));
  });

  test('compares the hint, when best, with the runner-up', () {
    // Given
    final (thought, notes) = _thought({
      'QC': [3],
      'AS': [1],
    });

    // When
    final result = _after(20, thought, notes);

    // Then
    expect((result.best, result.rival), (card('QC'), card('AS')));
    expect(notes.isHint, isTrue);
  });

  test('a small lead in uneven scores is a close call', () {
    // Given: level but for one deal in eight
    final (thought, notes) = _thought({
      'QC': [1, -9, 1, -9, 1, -9, 1, -9],
      'AS': [-9, 1, -9, 1, -9, 1, -9, 2],
    });

    // When
    final result = _after(16, thought, notes);

    // Then
    expect((result.best, result.isClose), (card('AS'), true));
  });

  test('a few deals are never enough to be sure', () {
    // Given
    final (thought, notes) = _thought({
      'QC': [1],
      'AS': [3],
    });

    // When
    final result = _after(9, thought, notes);

    // Then
    expect(result.isClose, isTrue);
  });

  test('card points split cards that pay the same', () {
    // Given
    final (thought, notes) = _thought(
      {
        'QC': [1],
        'AS': [1],
      },
      cardPoints: {'QC': 60, 'AS': 70},
    );

    // When
    final result = _after(1, thought, notes);

    // Then
    expect(result.best, card('AS'));
  });

  test('does nothing when no deal can be imagined', () {
    // Given
    final (thought, _) = _thought({
      'QC': [1],
      'AS': [1],
    }, imaginer: _Imagines(isStuck: true));

    // When
    thought.step();

    // Then
    expect((thought.dealsTried, thought.advice), (0, null));
  });
}
