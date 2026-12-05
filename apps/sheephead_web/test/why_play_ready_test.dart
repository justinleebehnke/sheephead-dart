import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/ready_screen.dart';
import 'package:sheephead_web/src/why_play_screen.dart';

void main() {
  testWidgets('skipping the opener still counts it as seen', (tester) async {
    // Given
    final earned = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => WhyPlayScreen(onFinished: earned.add),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Then
    expect(earned, [3]);
  });

  testWidgets('ready to play opens a first game', (tester) async {
    // Given
    final earned = <int>[];
    var played = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReadyScreen(
          onFinished: earned.add,
          onPlay: (_) async => played++,
        ),
      ),
    );

    // When
    await tester.tap(find.text('Play my first game'));
    await tester.pump();

    // Then
    expect(earned, [3]);
    expect(played, 1);
  });
}
