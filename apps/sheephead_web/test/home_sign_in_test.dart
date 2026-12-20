@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/account_keeper.interface.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/home_screen.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;
  @override
  void remember(String code, String token) {}
}

class _FakeKeeper implements IAccountKeeper {
  @override
  final ValueNotifier<String?> name = ValueNotifier(null);
  @override
  Future<bool> chooseName(String name) async {
    this.name.value = name;
    return true;
  }

  _FakeKeeper(String? email) : email = ValueNotifier(email);
  @override
  final ValueNotifier<String?> email;
  @override
  Future<bool> requestLink(String email) async => true;
  @override
  String? get session => null;
  @override
  void signOut() {}
}

Future<void> _home(
  WidgetTester tester,
  IAccountKeeper keeper,
  Future<bool>? signIn, {
  String? humanRankedCode,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: HomeScreen(
        games: GameFactory(Uri.parse('http://unused.invalid'), _NoSeats()),
        account: keeper,
        signIn: signIn,
        humanRankedCode: humanRankedCode,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('a player who followed a sign-in link is told who they are '
      'signed in as', (tester) async {
    // When
    await _home(tester, _FakeKeeper('ann@example.com'), Future.value(true));

    // Then
    expect(find.text('Signed in as ann@example.com'), findsOneWidget);
    expect(find.byTooltip('ann@example.com'), findsOneWidget);
  });

  testWidgets('a first sign-in asks what to call the player, any name they '
      'like', (tester) async {
    // Given
    final keeper = _FakeKeeper('ann@example.com');
    await _home(tester, keeper, Future.value(true));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(find.byKey(const Key('name-field')), 'Grandma Ann');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Then
    expect(keeper.name.value, 'Grandma Ann');
    expect(find.byKey(const Key('name-field')), findsNothing);
  });

  testWidgets('a player who already has a name is not asked again', (
    tester,
  ) async {
    // Given
    final keeper = _FakeKeeper('ann@example.com')..name.value = 'Ann';

    // When
    await _home(tester, keeper, Future.value(true));
    await tester.pumpAndSettle();

    // Then
    expect(find.byKey(const Key('name-field')), findsNothing);
  });

  testWidgets('a stale sign-in link says to ask for a new one', (tester) async {
    // When
    await _home(tester, _FakeKeeper(null), Future.value(false));

    // Then
    expect(find.textContaining('Ask for a new one'), findsOneWidget);
    expect(find.byTooltip('Sign in'), findsOneWidget);
  });

  testWidgets(
    'opened normally, the home screen says nothing about signing in',
    (tester) async {
      // When
      await _home(tester, _FakeKeeper(null), null);

      // Then
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('a signed-in player may play a ranked match', (tester) async {
    // When
    await _home(tester, _FakeKeeper('ann@example.com'), null);

    // Then
    expect(find.text('Ranked match'), findsOneWidget);
  });

  testWidgets('signed out, no ranked match is offered', (tester) async {
    // When
    await _home(tester, _FakeKeeper(null), null);

    // Then
    expect(find.text('Ranked match'), findsNothing);
  });

  testWidgets('a signed-in player may enter the tournament', (tester) async {
    // When
    await _home(tester, _FakeKeeper('ann@example.com'), null);

    // Then
    expect(find.text('Tournament'), findsOneWidget);
  });

  testWidgets('signed out, no tournament is offered', (tester) async {
    // When
    await _home(tester, _FakeKeeper(null), null);

    // Then
    expect(find.text('Tournament'), findsNothing);
  });

  testWidgets('a signed-in player may open a ranked match against people, '
      'four- or five-handed', (tester) async {
    // Given
    await _home(tester, _FakeKeeper('ann@example.com'), null);

    // When
    await tester.tap(find.text('Ranked vs people'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('New match, 4 players'), findsOneWidget);
    expect(find.text('New match, 5 players'), findsOneWidget);
    expect(find.text('Standings ›'), findsOneWidget);
  });

  testWidgets('signed out, no ranked match against people is offered', (
    tester,
  ) async {
    // When
    await _home(tester, _FakeKeeper(null), null);

    // Then
    expect(find.text('Ranked vs people'), findsNothing);
  });

  testWidgets('a ranked match link opened signed out asks the player to '
      'sign in', (tester) async {
    // When
    await _home(tester, _FakeKeeper(null), null, humanRankedCode: 'ABCD');

    // Then
    expect(find.textContaining('Sign in to join'), findsOneWidget);
  });
}
