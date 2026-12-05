import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/pick_screen.dart';

const PickQuestion _strong = (
  hand: [
    Card(Suit.clubs, Rank.queen),
    Card(Suit.diamonds, Rank.seven),
    Card(Suit.spades, Rank.queen),
    Card(Suit.hearts, Rank.queen),
    Card(Suit.clubs, Rank.jack),
    Card(Suit.hearts, Rank.ace),
  ],
  seat: 2,
  isSeatShown: true,
  isPick: true,
  count: 34,
  need: 16,
  values: [9, 7, 7, 5, 5, 1],
  scale: 'The count: every trump 5.',
);

class _FakeMaker implements IPickQuestionMaker {
  @override
  List<PickQuestion> make(PickLevel level, int count) =>
      List.filled(count, _strong);
}

Future<List<int>> _answer(
  WidgetTester tester,
  String? button, {
  PickLevel level = PickLevel.basic,
}) async {
  final earned = <int>[];
  IPickDrill drill() => PickDrill(_FakeMaker(), level, 1);
  final isClose = level == PickLevel.advanced;
  await tester.pumpWidget(
    MaterialApp(
      home: PickScreen(
        title: 'Picking',
        level: level,
        drill: drill(),
        again: drill,
        rater: isClose
            ? const AgreementRater(2)
            : const StarRater(Duration(minutes: 5)),
        limit: isClose ? null : const Duration(minutes: 5),
        onFinished: earned.add,
      ),
    ),
  );
  if (button != null) {
    await tester.tap(find.text(button));
    await tester.pump(const Duration(seconds: 1));
  }
  return earned;
}

void main() {
  testWidgets('picking a strong hand earns three stars', (tester) async {
    // When
    final earned = await _answer(tester, 'Pick');

    // Then
    expect(earned, [3]);
  });

  testWidgets('passing a strong hand explains it in plain words', (
    tester,
  ) async {
    // When
    await _answer(tester, 'Pass');

    // Then
    expect(find.textContaining('strong from any seat'), findsOneWidget);
  });

  testWidgets('the AI\'s count is shown only when asked for', (tester) async {
    // Given
    await _answer(tester, 'Pass');

    // When
    await tester.tap(find.text('How our AI counts it'));
    await tester.pump();

    // Then
    expect(find.textContaining('= 34'), findsOneWidget);
  });

  testWidgets('a close call speaks of our AI, not of right and wrong', (
    tester,
  ) async {
    // When
    await _answer(tester, 'Pass', level: PickLevel.advanced);

    // Then
    expect(find.text('Different from our AI: it picks.'), findsOneWidget);
  });

  testWidgets('a close call always shows the count', (tester) async {
    // When
    await _answer(tester, 'Pick', level: PickLevel.advanced);

    // Then
    expect(find.textContaining('= 34'), findsOneWidget);
  });

  testWidgets('a close call has no clock', (tester) async {
    // When
    await _answer(tester, 'Pick', level: PickLevel.advanced);

    // Then
    expect(find.textContaining('3 stars: no mistakes in'), findsNothing);
  });

  testWidgets('the seat is shown when it matters', (tester) async {
    // When
    await _answer(tester, null, level: PickLevel.intermediate);

    // Then
    expect(find.text('You are third to choose'), findsOneWidget);
  });

  testWidgets('a close call with its count fits on a small phone', (
    tester,
  ) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // When
    await _answer(tester, 'Pass', level: PickLevel.advanced);

    // Then
    expect(tester.takeException(), isNull);
  });
}
