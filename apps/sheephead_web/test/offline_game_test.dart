@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/home_screen.dart';
import 'package:sheephead_web/src/partner_gauge.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';

/// Plays against the computer by tapping, as a person would.
void main() {
  testWidgets('a whole hand can be played against the computer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );
    await tester.tap(find.text('Play now'));
    await tester.pumpAndSettle();

    for (var step = 0; step < 300; step++) {
      if (find.text('Hand result').evaluate().isNotEmpty) break;
      await _takeATurn(tester);
    }

    expect(find.text('Hand result'), findsOneWidget, reason: _screenText());
    expect(find.text('Next hand'), findsOneWidget);
  });

  testWidgets('a finished hand is reviewed from the deal to its result, and '
      'the last one again while the next is played', (tester) async {
    // Given
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );
    await tester.tap(find.text('Play now'));
    await tester.pumpAndSettle();
    for (var step = 0; step < 300; step++) {
      if (find.text('Hand result').evaluate().isNotEmpty) break;
      await _takeATurn(tester);
    }

    // When
    await tester.tap(find.text('Review hand'));
    await tester.pumpAndSettle();

    // Then: from the deal on, with the AI's word on each decision
    expect(find.textContaining('dealt.'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Our AI'), findsOneWidget);
    for (var i = 0; i < 60 && find.text('Done').evaluate().isEmpty; i++) {
      await tester.tap(find.text('Next'));
      await tester.pump();
    }
    expect(find.text('The hand is over.'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // And: back where they were, and once more from the menu
    await tester.tap(find.text('Next hand'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Help settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review the last hand'));
    await tester.pumpAndSettle();
    expect(find.textContaining('dealt.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('a whole hand can be played against the strongest computer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );
    await _customize(tester);
    await tester.tap(find.byKey(const Key('opponents')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Strongest').last);
    await tester.pumpAndSettle();

    // When
    await _done(tester);
    await tester.tap(find.text('Play now'));
    await tester.pumpAndSettle();
    for (var step = 0; step < 300; step++) {
      if (find.text('Hand result').evaluate().isNotEmpty) break;
      await _takeATurn(tester);
    }

    // Then
    expect(find.text('Hand result'), findsOneWidget, reason: _screenText());
  });

  testWidgets('at five seats you deal first and sit out, then play the next '
      'hand', (tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );
    await _customize(tester);
    await tester.tap(find.byKey(const Key('seats')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 (dealer sits)').last);
    await tester.pumpAndSettle();

    // When
    await _done(tester);
    await tester.tap(find.text('Play now'));
    await tester.pumpAndSettle();

    // Then
    expect(
      find.textContaining('You deal this hand and sit out'),
      findsOneWidget,
    );
    for (var step = 0; step < 300; step++) {
      if (find.text('Pick').evaluate().isNotEmpty ||
          find.textContaining('tap a card').evaluate().isNotEmpty) {
        break;
      }
      final next = find.widgetWithText(FilledButton, 'Next hand');
      if (next.evaluate().isNotEmpty) {
        await tester.tap(next);
        await tester.pumpAndSettle();
        continue;
      }
      await _takeATurn(tester);
    }
    expect(
      find.textContaining('Player 1 deals and sits out'),
      findsOneWidget,
      reason: _screenText(),
    );
  });

  testWidgets('a player who steps away has the computer play for them, and '
      'can come back', (tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );
    await tester.tap(find.text('Play now'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.byTooltip('Play for me'));
    await tester.pumpAndSettle();

    // Then: nobody waits on the player; the computer plays the game out.
    expect(find.textContaining('playing for you'), findsOneWidget);
    expect(find.text('Game over'), findsOneWidget, reason: _screenText());

    // When
    await tester.tap(find.text("I'm back"));
    await tester.pumpAndSettle();

    // Then
    expect(find.textContaining('playing for you'), findsNothing);
  });

  testWidgets('a game can be 20 rounds, set in the settings, which offer '
      'no presets', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );

    // When
    await _customize(tester);
    await tester.tap(find.byKey(const Key('rounds')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20').last);
    await tester.pumpAndSettle();

    // Then
    for (final preset in ['Standard', 'Beginner', 'Teaching']) {
      expect(find.text(preset), findsNothing);
    }
    expect(
      tester.widget<DropdownButton<int>>(find.byKey(const Key('rounds'))).value,
      20,
    );
  });

  testWidgets('the last trick and lay downs play themselves by default', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );

    await _customize(tester);
    for (final setting in [
      'Play the last trick automatically',
      'Lay down automatically',
    ]) {
      final tile = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, setting),
      );
      expect(tile.value, isTrue, reason: setting);
    }
    final faceUp = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Face up, for teaching'),
    );
    expect(faceUp.value, isFalse);
    final timer = tester.widget<DropdownButton<int>>(
      find.byKey(const Key('turn-timer')),
    );
    expect(timer.value, 0, reason: 'the turn timer is off by default');
  });

  testWidgets('partner odds are on by default; a player shows them and why', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        ),
      ),
    );
    await tester.tap(find.text('Play now'));
    await tester.pumpAndSettle();

    final chip = find.byWidgetPredicate(
      (w) => w is PartnerGauge && '${w.key}'.contains('partner-odds'),
    );
    for (var step = 0; step < 600 && chip.evaluate().isEmpty; step++) {
      final next = find.widgetWithText(FilledButton, 'Next hand');
      if (next.evaluate().isNotEmpty) {
        await tester.tap(next);
        await tester.pumpAndSettle();
        continue;
      }
      await _takeATurn(tester);
    }
    expect(chip, findsWidgets, reason: _screenText());

    await tester.tap(chip.first);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.search), findsWidgets);
    await tester.pump(const Duration(seconds: 30));
  });
}

/// Opens the table settings, as a person would.
Future<void> _customize(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('settings')));
  await tester.pumpAndSettle();
}

/// Closes the table settings, back to the ways to play.
Future<void> _done(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('settings-done')));
  await tester.pumpAndSettle();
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
  // Let the other players' moves come through, at the game's pace.
  await tester.pump(const Duration(seconds: 2));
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
