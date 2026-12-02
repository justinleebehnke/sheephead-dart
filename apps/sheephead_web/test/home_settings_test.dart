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

Future<void> _home(WidgetTester tester, ISettingsStore settings) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: HomeScreen(
        games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        settings: settings,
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
    expect(find.text('Play against the computer'), findsOneWidget);
    expect(find.byKey(const Key('rounds')), findsNothing);
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rounds')), findsOneWidget);
  });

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
}
