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
  leader: 2,
  winner: 0,
  reason: TrickReason.nobodyFollowed,
);

class _FakeMaker implements ITrickQuestionMaker {
  @override
  List<TrickQuestion> make(int count) => List.filled(count, _nineHolds);
}

ITrickDrill _drill() => TrickDrill(_FakeMaker(), 1);

List<String> _cards(WidgetTester tester) => [
  for (final w in tester.widgetList<CardWidget>(find.byType(CardWidget)))
    w.card.label,
];

Future<List<int>> _show(WidgetTester tester) async {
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
  return earned;
}

Future<List<int>> _tap(WidgetTester tester, String label) async {
  final earned = await _show(tester);
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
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

  testWidgets('the cards land one by one, the lead first, from its seat', (
    tester,
  ) async {
    // Given
    await _show(tester);
    final first = _cards(tester);

    // When
    await tester.pump(const Duration(seconds: 2));

    // Then: across led, then right, me, left
    expect(first, ['9♣']);
    expect(_cards(tester).toSet(), {'9♣', 'A♥', '10♠', 'K♥'});
    expect(
      tester.getCenter(find.byKey(const Key('played-across'))).dy,
      lessThan(tester.getCenter(find.byKey(const Key('played-me'))).dy),
    );
    expect(
      tester.widget<CardWidget>(find.byKey(const Key('played-across'))).card,
      _nineHolds.cards.first,
    );
  });

  testWidgets('the led card stays marked', (tester) async {
    // When
    await _show(tester);
    await tester.pump(const Duration(seconds: 2));

    // Then
    expect(find.text('Led'), findsOneWidget);
  });

  testWidgets('no card shows the trump star, which would give it away', (
    tester,
  ) async {
    // When
    await _show(tester);
    await tester.pump(const Duration(seconds: 2));

    // Then
    expect(
      tester
          .widgetList<CardWidget>(find.byType(CardWidget))
          .any((w) => w.isHintShown),
      isFalse,
    );
  });

  testWidgets('with animations off, the whole trick is there at once', (
    tester,
  ) async {
    // Given
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    // When
    await _show(tester);

    // Then
    expect(_cards(tester), hasLength(4));
  });
}
