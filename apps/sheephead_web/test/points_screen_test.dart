import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/points_screen.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);

const _king = Card(Suit.hearts, Rank.king);
const _seven = Card(Suit.diamonds, Rank.seven);

Future<List<int>> _answer(
  WidgetTester tester,
  List<String> taps, {
  List<Card> deck = const [_king, _seven],
}) async {
  IPointsDrill drill() => PointsDrill(deck, _trump);
  final earned = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      home: PointsScreen(
        drill: drill(),
        again: drill,
        rater: const StarRater(Duration(minutes: 5)),
        limit: const Duration(minutes: 5),
        onFinished: earned.add,
      ),
    ),
  );
  for (final points in taps) {
    await tester.tap(find.widgetWithText(FilledButton, points));
    await tester.pump();
  }
  return earned;
}

void main() {
  testWidgets('valuing the K at 4 and the 7♦ at 0 earns three stars', (
    tester,
  ) async {
    // When
    final earned = await _answer(tester, ['4', '0']);

    // Then
    expect(earned, [3]);
  });

  testWidgets('a wrong value for a king shows its memory aid', (tester) async {
    // When
    await _answer(tester, ['3']);

    // Then
    expect(find.textContaining('Sharpen the ends of a K'), findsOneWidget);
  });

  testWidgets('the 7♦ reminds that strength is not points', (tester) async {
    // When
    await _answer(tester, ['0'], deck: const [_seven, _king]);

    // Then
    expect(find.textContaining('worth nothing'), findsOneWidget);
  });

  testWidgets('a wrong value fits on a small phone', (tester) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // When
    await _answer(tester, ['3']);

    // Then
    expect(tester.takeException(), isNull);
  });
}
