import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/trick_screen.dart';

const TrickQuestion _nineHolds = (
  cards: [
    Card(Suit.clubs, Rank.nine),
    Card(Suit.hearts, Rank.ace),
    Card(Suit.spades, Rank.ten),
    Card(Suit.hearts, Rank.king),
  ],
  winner: 0,
  reason: TrickReason.nobodyFollowed,
);

class _FakeMaker implements ITrickQuestionMaker {
  @override
  List<TrickQuestion> make(int count) => List.filled(count, _nineHolds);
}

ITrickDrill _drill() => TrickDrill(_FakeMaker(), 1);

Future<List<int>> _tap(WidgetTester tester, String label) async {
  final earned = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      home: TrickScreen(
        drill: _drill(),
        again: _drill,
        rater: const StarRater(Duration(minutes: 5)),
        limit: const Duration(minutes: 5),
        onFinished: earned.add,
      ),
    ),
  );
  await tester.tap(
    find.byWidgetPredicate((w) => w is CardWidget && w.card.label == label),
  );
  await tester.pump(const Duration(seconds: 1));
  return earned;
}

void main() {
  testWidgets('the 9 of clubs led and never followed wins: three stars', (
    tester,
  ) async {
    // When
    final earned = await _tap(tester, '9♣');

    // Then
    expect(earned, [3]);
  });

  testWidgets('picking the ace of hearts explains why the 9 held', (
    tester,
  ) async {
    // When
    await _tap(tester, 'A♥');

    // Then
    expect(
      find.textContaining('No one else played clubs or trump'),
      findsOneWidget,
    );
  });

  testWidgets('a missed trick fits on a small phone', (tester) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // When
    await _tap(tester, 'A♥');

    // Then
    expect(tester.takeException(), isNull);
  });
}
