@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/home_screen.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';
import 'package:sheephead_web/src/table_screen.dart';

/// Opens an online table from the home screen, as a person would, against a
/// real server running in this process.
void main() {
  late IRunningServer server;

  setUpAll(() async => server = await startServer());
  tearDownAll(() => server.close());

  testWidgets('opening an online table with 3 computer players shows the '
      'table', (tester) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Widget tests fake every HttpClient; this one talks to a real server.
    HttpOverrides.global = null;

    // Given
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(games: GameFactory(server.baseUri, _MemorySeats())),
      ),
    );
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('ai-seats')));
    await tester.tap(find.byKey(const Key('ai-seats')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settings-done')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Play with friends'));
    await tester.pumpAndSettle();

    // When
    await tester.ensureVisible(find.text('Open a new table'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open a new table'));
    for (var i = 0; i < 500; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.byType(TableScreen).evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 500));

    // Then
    final error = find.textContaining('wrong');
    expect(
      find.byType(TableScreen),
      findsOneWidget,
      reason: error.evaluate().isEmpty
          ? 'still on the home screen'
          : (error.evaluate().first.widget as Text).data,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('watching a table that allows observers shows it face up', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    HttpOverrides.global = null;

    // Given
    final created = await tester.runAsync(
      () => http.post(
        server.baseUri.resolve('/tables'),
        body: jsonEncode({'allowObservers': true}),
      ),
    );
    final code = (jsonDecode(created!.body) as Map)['code'] as String;
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(games: GameFactory(server.baseUri, _MemorySeats())),
      ),
    );
    await tester.tap(find.text('Join with a code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Your name'), 'Jan');
    await tester.enterText(find.widgetWithText(TextField, 'Table code'), code);

    // When
    await tester.ensureVisible(find.text('Watch'));
    await tester.tap(find.text('Watch'));
    for (var i = 0; i < 500; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.byType(TableScreen).evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 500));

    // Then
    expect(find.text('Watching table $code'), findsOneWidget);
    expect(find.byKey(const Key('revealed-hand-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an invite link names the host and seats the friend', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    HttpOverrides.global = null;

    // Given
    final games = GameFactory(server.baseUri, _MemorySeats());
    final code = (await tester.runAsync(
      () => games.lobby().openTable(rounds: 1, aiSeats: 2),
    ))!;
    final host = (await tester.runAsync(
      () => games.lobby().sitDown(code, 'Jake'),
    ))!;
    addTearDown(host.close);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(games: games, inviteCode: code),
      ),
    );
    for (var i = 0; i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.textContaining('invited').evaluate().isNotEmpty) break;
    }
    expect(find.text('Jake invited you to play'), findsOneWidget);
    expect(find.text('Table $code · 1 seat open'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Your name'), 'Hoss');

    // When
    await tester.tap(find.text('Take a seat'));
    for (var i = 0; i < 500; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.byType(TableScreen).evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 500));

    // Then
    expect(find.text('Table $code'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('table settings show the app and server versions', (
    tester,
  ) async {
    HttpOverrides.global = null;
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Given
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(games: GameFactory(server.baseUri, _MemorySeats())),
      ),
    );
    await tester.tap(find.byKey(const Key('settings')));
    await tester.pumpAndSettle();

    // When
    for (var i = 0; i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find
          .textContaining('Server $sheepheadVersion')
          .evaluate()
          .isNotEmpty) {
        break;
      }
    }

    // Then
    expect(
      find.textContaining('Expects server $sheepheadVersion'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Server $sheepheadVersion (build dev)'),
      findsOneWidget,
    );
  });
}

class _MemorySeats implements ISeatStore {
  final _tokens = <String, String>{};

  @override
  String? tokenFor(String code) => _tokens[code];

  @override
  void remember(String code, String token) => _tokens[code] = token;
}
