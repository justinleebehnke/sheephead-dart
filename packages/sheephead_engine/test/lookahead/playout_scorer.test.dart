import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);

/// Taken, all three, by the right player: 75 card points.
final _tricks = ['9C KC 10C AC', '9H KH 10H AH', '9S KS 10S AS'];

PlayoutScoreDto _score(PlayerViewDto view, {required String jackIn}) {
  final config = GameConfig.spitzer4();
  final so = soFar(view);
  const seats = ['me', 'left', 'across', 'right'];
  return PlayoutScorer(config, _trump, HandSettlement(config, _trump)).score(
    so,
    ImaginedDealDto(
      hands: [for (final s in seats) s == jackIn ? cards('JD') : <Card>[]],
      bury: const [],
    ),
    so.history,
  );
}

void main() {
  PlayerViewDto view({int picker = 1, int? stealer, bool isDoubles = false}) =>
      trickView(
        hand: 'QC',
        picker: picker,
        stealer: stealer,
        isDoubles: isDoubles,
        history: _tricks,
      );

  test('a defender is paid as the payout table says', () {
    // When: left picked with across; they took no trick (−6), and the
    // picker owes everyone 4 for it
    final score = _score(view(), jackIn: 'across');

    // Then
    expect(score.points, 6 + 4);
    expect(score.cardPoints, 75);
  });

  test('the picker pays every other player for taking no trick', () {
    // When
    final score = _score(view(picker: 0), jackIn: 'across');

    // Then
    expect(score.points, -6 - 12);
  });

  test('the partner shares the picker\'s result', () {
    // When: right picked and took every trick
    final score = _score(view(picker: 3), jackIn: 'me');

    // Then
    expect(score.points, 3);
    expect(score.cardPoints, 75);
  });

  test('a picker holding the J♦ is alone', () {
    // When
    final score = _score(view(picker: 3), jackIn: 'right');

    // Then
    expect(score.points, -9);
  });

  test('a stealer is alone whoever holds the J♦', () {
    // When
    final score = _score(view(picker: 1, stealer: 3), jackIn: 'me');

    // Then
    expect(score.points, -9);
  });

  test('a doubles hand pays double', () {
    // When
    final score = _score(view(picker: 3, isDoubles: true), jackIn: 'me');

    // Then
    expect(score.points, 6);
  });
}
