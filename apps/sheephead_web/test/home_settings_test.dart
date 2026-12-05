@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/home_screen.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;

  @override
  void remember(String code, String token) {}
}

class _FakeSettings implements ISettingsStore {
  _FakeSettings([this.saved]);
  String? saved;

  @override
  String? load() => saved;

  @override
  void save(String json) => saved = json;
}

Future<void> _home(
  WidgetTester tester,
  ISettingsStore settings, {
  ISettingsStore? pace,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: HomeScreen(
        games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        settings: settings,
        pace: pace,
      ),
    ),
  );
}

void main() {
  testWidgets('the first screen is for playing; settings wait behind a gear', (
    tester,
  ) async {
    // When
    await _home(tester, _FakeSettings());

    // Then
    expect(find.text('Play now'), findsOneWidget);
    expect(find.byKey(const Key('rounds')), findsNothing);
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rounds')), findsOneWidget);
  });

  testWidgets(
    'the first screen asks nothing; joining friends is one tap away',
    (tester) async {
      // Given
      await _home(tester, _FakeSettings());
      expect(find.widgetWithText(TextField, 'Table code'), findsNothing);
      expect(find.widgetWithText(TextField, 'Your name'), findsNothing);

      // When
      await tester.tap(find.text('Play with friends'));
      await tester.pumpAndSettle();

      // Then
      expect(find.text('Open a new table'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Table code'), findsOneWidget);
    },
  );

  testWidgets('a changed setting is saved on the device', (tester) async {
    // Given
    final settings = _FakeSettings();
    await _home(tester, settings);
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.byKey(const Key('rounds')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20').last);
    await tester.pumpAndSettle();

    // Then
    expect(settings.saved, contains('"rounds":20'));
  });

  testWidgets('saved settings are there on the next visit', (tester) async {
    // When
    await _home(tester, _FakeSettings('{"rounds":12}'));
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();

    // Then
    expect(
      find.descendant(
        of: find.byKey(const Key('rounds')),
        matching: find.text('12'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the pace can be set from the home screen too, and is the same '
      'pace the table uses', (tester) async {
    // Given: a pace saved at a table, with a help switched on there.
    final pace = _FakeSettings('{"card":3,"cardGuide":true}');
    await _home(tester, _FakeSettings(), pace: pace);
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('pace-trick')), 200);

    // Then
    expect(
      tester
          .widget<DropdownButton<double>>(find.byKey(const Key('pace-card')))
          .value,
      3,
    );

    // When
    await tester.tap(find.byKey(const Key('pace-trick')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('8 s').last);
    await tester.pumpAndSettle();

    // Then
    expect(pace.saved, contains('"trick":8'));
    expect(pace.saved, contains('"cardGuide":true'));
  });
}
