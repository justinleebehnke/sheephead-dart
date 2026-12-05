import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/strength_screen.dart';

const _judge = StrengthJudge(TrumpEvaluator(TrumpOrders.spitzer));

IPairDrill _tenOrKing() => PairDrill(const [
  (Card(Suit.clubs, Rank.king), Card(Suit.clubs, Rank.ten)),
], _judge);

Future<List<int>> _play(WidgetTester tester, String tap) async {
  final earned = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      home: StrengthScreen(
        title: 'Tens beat kings',
        tip: 'Tens beat kings!',
        drill: _tenOrKing(),
        again: _tenOrKing,
        rater: const StarRater(Duration(minutes: 5)),
        limit: const Duration(minutes: 5),
        onFinished: earned.add,
      ),
    ),
  );
  await tester.tap(
    find.byWidgetPredicate((w) => w is CardWidget && w.card.label == tap),
  );
  await tester.pumpAndSettle();
  return earned;
}

void main() {
  testWidgets('tapping the ten over the king earns three stars', (
    tester,
  ) async {
    // When
    final earned = await _play(tester, '10♣');

    // Then
    expect(earned, [3]);
  });

  testWidgets('tapping the king is a mistake: one star', (tester) async {
    // When
    final earned = await _play(tester, 'K♣');

    // Then
    expect(earned, [1]);
  });

  testWidgets('a missed answer fits on a small phone', (tester) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // When
    await _play(tester, 'K♣');

    // Then
    expect(tester.takeException(), isNull);
  });
}
