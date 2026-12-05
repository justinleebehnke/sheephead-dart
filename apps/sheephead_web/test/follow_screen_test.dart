import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/follow_screen.dart';

const _kh = Card(Suit.hearts, Rank.king);
const _jh = Card(Suit.hearts, Rank.jack);

const FollowQuestion _heartsLed = (
  lead: Card(Suit.hearts, Rank.ace),
  hand: [_kh, _jh],
  legal: [_kh],
  reason: FollowReason.queenJackIsTrump,
);

class _FakeMaker implements IFollowQuestionMaker {
  @override
  List<FollowQuestion> make(int count) => List.filled(count, _heartsLed);
}

IFollowDrill _drill() => FollowDrill(_FakeMaker(), 1);

Finder _card(String label) =>
    find.byWidgetPredicate((w) => w is CardWidget && w.card.label == label);

Future<List<int>> _answer(WidgetTester tester, List<String> taps) async {
  final earned = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      home: FollowScreen(
        drill: _drill(),
        again: _drill,
        rater: const StarRater(Duration(minutes: 5)),
        limit: const Duration(minutes: 5),
        onFinished: earned.add,
      ),
    ),
  );
  for (final label in taps) {
    await tester.tap(_card(label).last);
    await tester.pump();
  }
  await tester.tap(find.text('Check'));
  await tester.pump(const Duration(seconds: 1));
  return earned;
}

void main() {
  testWidgets('playing only the plain heart earns three stars', (tester) async {
    // When
    final earned = await _answer(tester, ['K♥']);

    // Then
    expect(earned, [3]);
  });

  testWidgets('choosing the jack too explains that jacks are trump', (
    tester,
  ) async {
    // When
    await _answer(tester, ['K♥', 'J♥']);

    // Then
    expect(find.textContaining('Queens and jacks are trump'), findsOneWidget);
  });

  testWidgets('after a miss, Next finishes with one star', (tester) async {
    // Given
    final earned = await _answer(tester, ['J♥']);

    // When
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Then
    expect(earned, [1]);
  });

  testWidgets('a missed answer fits on a small phone', (tester) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // When
    await _answer(tester, ['J♥']);

    // Then
    expect(tester.takeException(), isNull);
  });
}
