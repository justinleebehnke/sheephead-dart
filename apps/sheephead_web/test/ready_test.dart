import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/ready_screen.dart';

void main() {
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
