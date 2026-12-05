import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/pick_screen.dart';

PickHand _hand(int seat, int count) => (
  hand: const [
    Card(Suit.clubs, Rank.queen),
    Card(Suit.diamonds, Rank.seven),
    Card(Suit.spades, Rank.queen),
    Card(Suit.hearts, Rank.queen),
    Card(Suit.clubs, Rank.jack),
    Card(Suit.hearts, Rank.ace),
  ],
  seat: seat,
  count: count,
  need: 20,
  values: const [9, 7, 7, 5, 5, 1],
);

/// Hand 1 is the safer pick.
PickQuestion _question({required bool sameSeat}) => (
  hands: [_hand(sameSeat ? 2 : 0, 22), _hand(sameSeat ? 2 : 3, 34)],
  isSeatShown: true,
  safestFirst: const [1, 0],
  scale: 'The count: every trump 5.',
);

class _FakeMaker implements IPickQuestionMaker {
  _FakeMaker(this.sameSeat);
  final bool sameSeat;

  @override
  List<PickQuestion> make(PickLevel level, int count) =>
      List.filled(count, _question(sameSeat: sameSeat));
}

Future<List<int>> _rank(
  WidgetTester tester,
  List<int> taps, {
  PickLevel level = PickLevel.basic,
}) async {
  final earned = <int>[];
  final sameSeat = level != PickLevel.intermediate;
  IPickDrill drill() => PickDrill(_FakeMaker(sameSeat), level, 1);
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
  for (final hand in taps) {
    await tester.tap(find.byKey(Key('pick-hand-$hand')));
    await tester.pump();
  }
  await tester.pump(const Duration(seconds: 1));
  return earned;
}

void main() {
  testWidgets('choosing the hand our AI finds safer earns three stars', (
    tester,
  ) async {
    // When
    final earned = await _rank(tester, [1]);

    // Then
    expect(earned, [3]);
  });

  testWidgets('choosing the other hand shows our AI\'s choice and counts, '
      'never "wrong"', (tester) async {
    // When
    await _rank(tester, [0]);

    // Then
    expect(find.textContaining('Our AI finds the other hand safer'), findsOne);
    expect(find.text('Our AI'), findsOneWidget);
    expect(find.text('Count 34, needs 20: +14'), findsOneWidget);
    expect(find.textContaining('rong'), findsNothing);
  });

  testWidgets('a close call shows each card\'s count and has no clock', (
    tester,
  ) async {
    // When
    await _rank(tester, [1], level: PickLevel.advanced);

    // Then
    expect(find.textContaining('= 34'), findsOneWidget);
    expect(find.textContaining('3 stars:'), findsNothing);
  });

  testWidgets('one seat for all the hands is shown once', (tester) async {
    // When
    await _rank(tester, [], level: PickLevel.advanced);

    // Then
    expect(find.text('You are third to choose'), findsOneWidget);
  });

  testWidgets('hands in different seats each show their seat', (tester) async {
    // When
    await _rank(tester, [], level: PickLevel.intermediate);

    // Then
    expect(find.text('You are first to choose'), findsOneWidget);
    expect(find.text('You are the dealer, last to choose'), findsOneWidget);
  });

  for (final level in PickLevel.values) {
    testWidgets('$level, answered, fits on a small phone', (tester) async {
      // Given
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // When
      await _rank(tester, [0], level: level);

      // Then
      expect(tester.takeException(), isNull);
    });
  }
}
