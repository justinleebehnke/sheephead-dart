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

const FollowQuestion _noHearts = (
  lead: Card(Suit.hearts, Rank.ace),
  hand: [_jh, Card(Suit.clubs, Rank.ace)],
  legal: [_jh, Card(Suit.clubs, Rank.ace)],
  reason: FollowReason.onlyQueenJackOfSuit,
);

class _FakeMaker implements IFollowQuestionMaker {
  _FakeMaker(this.question);
  final FollowQuestion question;

  @override
  List<FollowQuestion> make(int count) => List.filled(count, question);
}

IFollowDrill _drill(FollowQuestion q) => FollowDrill(_FakeMaker(q), 1);

Finder _card(String label) =>
    find.byWidgetPredicate((w) => w is CardWidget && w.card.label == label);

Future<List<int>> _show(WidgetTester tester, FollowQuestion question) async {
  final earned = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      home: FollowScreen(
        drill: _drill(question),
        again: () => _drill(question),
        rater: const StarRater(Duration(minutes: 5)),
        limit: const Duration(minutes: 5),
        onFinished: earned.add,
      ),
    ),
  );
  return earned;
}

Future<List<int>> _answer(
  WidgetTester tester,
  List<String> taps, {
  FollowQuestion question = _heartsLed,
}) async {
  final earned = await _show(tester, question);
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

  testWidgets('with nothing tapped, one button says any card is fine', (
    tester,
  ) async {
    // Given: hearts led, no hearts in the hand
    final earned = await _show(tester, _noHearts);

    // When
    await tester.tap(find.text('Any card is fine'));
    await tester.pump(const Duration(seconds: 1));

    // Then
    expect(earned, [3]);
  });

  testWidgets('tapping every card is just as right', (tester) async {
    // When
    final earned = await _answer(tester, ['A♣', 'J♥'], question: _noHearts);

    // Then
    expect(earned, [3]);
  });

  testWidgets('any card is fine is a miss when a suit must be followed', (
    tester,
  ) async {
    // Given
    await _show(tester, _heartsLed);

    // When
    await tester.tap(find.text('Any card is fine'));
    await tester.pump();

    // Then
    expect(find.textContaining('Not quite'), findsOneWidget);
  });
}
