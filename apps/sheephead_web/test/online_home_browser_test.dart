@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/home_screen.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';
import 'package:sheephead_web/src/table_screen.dart';

/// The home screen in a real browser against a running server:
///
///   flutter test --platform chrome test/online_home_browser_test.dart \
///       --dart-define=API=http://127.0.0.1:8090
const _api = String.fromEnvironment('API');

void main() {
  testWidgets(
    'opening an online table with 3 computer players shows the table',
    (tester) async {
      tester.view.physicalSize = const Size(600, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // Given
      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(games: GameFactory(Uri.parse(_api), _MemorySeats())),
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
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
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
    },
    skip: _api.isEmpty,
  );
}

class _MemorySeats implements ISeatStore {
  final _tokens = <String, String>{};

  @override
  String? tokenFor(String code) => _tokens[code];

  @override
  void remember(String code, String token) => _tokens[code] = token;
}
