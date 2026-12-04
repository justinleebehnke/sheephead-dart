import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/result_bar.dart';

Future<void> _bar(
  WidgetTester tester, {
  required int points,
  int ai = 2,
  double novice = -4,
  double width = 300,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: ResultBar(points: points, ai: ai, novice: novice),
        ),
      ),
    ),
  ),
);

double _x(WidgetTester tester, String marker) =>
    tester.getCenter(find.byKey(Key('bar-$marker'))).dx;

void main() {
  testWidgets('the novice, the AI and the player sit in score order', (
    tester,
  ) async {
    // When
    await _bar(tester, points: 6);

    // Then
    expect(_x(tester, 'novice'), lessThan(_x(tester, 'ai')));
    expect(_x(tester, 'ai'), lessThan(_x(tester, 'you')));
  });

  testWidgets('a score below the novice stretches the bar to the player', (
    tester,
  ) async {
    // When
    await _bar(tester, points: -9);

    // Then
    expect(_x(tester, 'you'), lessThan(_x(tester, 'novice')));
  });

  testWidgets('the player sits exactly as far along as their score', (
    tester,
  ) async {
    // Given: -4 to 10, so 3 is halfway
    await _bar(tester, points: 3, ai: 10);

    // Then
    final half = (_x(tester, 'novice') + _x(tester, 'ai')) / 2;
    expect(_x(tester, 'you'), closeTo(half, 0.5));
  });

  testWidgets('no best line is shown, only people-like players', (
    tester,
  ) async {
    // When
    await _bar(tester, points: 6);

    // Then
    expect(find.byKey(const Key('bar-best')), findsNothing);
  });

  testWidgets('every score is written out under the bar', (tester) async {
    // When
    await _bar(tester, points: 6, novice: -4.5);

    // Then
    expect(find.text('You +6'), findsOneWidget);
    expect(find.text('AI +2'), findsOneWidget);
    expect(find.text('Novice −4.5'), findsOneWidget);
  });

  testWidgets('when every score is the same, nothing breaks', (tester) async {
    // When
    await _bar(tester, points: 0, ai: 0, novice: 0);

    // Then
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('bar-you')), findsOneWidget);
  });

  testWidgets('on the narrowest phone, nothing overflows', (tester) async {
    // When
    await _bar(tester, points: -12, ai: -3, novice: -13.5, width: 272);

    // Then
    expect(tester.takeException(), isNull);
  });
}
