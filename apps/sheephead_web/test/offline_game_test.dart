@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/home_screen.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';

/// Plays against the computer by tapping, as a person would.
void main() {
  testWidgets('a whole hand can be played against the computer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );
    await tester.tap(find.text('Play against the computer'));
    await tester.pumpAndSettle();

    for (var step = 0; step < 300; step++) {
      if (find.text('Hand result').evaluate().isNotEmpty) break;
      await _takeATurn(tester);
    }

    expect(find.text('Hand result'), findsOneWidget, reason: _screenText());
    expect(find.text('Next hand'), findsOneWidget);
  });
}

/// Does whatever the screen asks: decide, bury, play, or continue.
Future<void> _takeATurn(WidgetTester tester) async {
  Future<bool> tapIfShown(String label) async {
    final button = find.widgetWithText(FilledButton, label);
    if (button.evaluate().isEmpty) return false;
    await tester.tap(button);
    await tester.pumpAndSettle();
    return true;
  }

  for (final label in [
    'Continue',
    'Pick',
    'Decline',
    'Bury',
    'Bury and announce',
  ]) {
    if (await tapIfShown(label)) return;
  }
  // The hand's cards are the full-size ones (cards on the table are small).
  final cards = find.byWidgetPredicate((w) => w is CardWidget && !w.small);
  if (find.textContaining('Choose two cards').evaluate().isNotEmpty) {
    await tester.tap(cards.at(0));
    await tester.pumpAndSettle();
    await tester.tap(cards.at(1));
    await tester.pumpAndSettle();
    return;
  }
  if (find.textContaining('tap a card').evaluate().isNotEmpty) {
    for (var i = 0; i < cards.evaluate().length; i++) {
      await tester.tap(cards.at(i), warnIfMissed: false);
      await tester.pumpAndSettle();
      if (find.textContaining('tap a card').evaluate().isEmpty) return;
    }
  }
  await tester.pumpAndSettle();
}

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;

  @override
  void remember(String code, String token) {}
}

String _screenText() => [
  for (final e in find.byType(Text).evaluate()) (e.widget as Text).data ?? '',
].join(' | ');
