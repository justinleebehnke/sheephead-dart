@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/account_keeper.interface.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/home_screen.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';
import 'package:sheephead_web/src/sign_in_outcome.dart';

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

  /// What following a link does, and the links followed.
  var outcome = SignInOutcome.signedIn;
  final followed = <String>[];
  @override
  Future<SignInOutcome> follow(String link) async {
    followed.add(link);
    if (outcome == SignInOutcome.signedIn) email.value = 'ann@example.com';
    return outcome;
  }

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
  String? signInLink, {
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
        signInLink: signInLink,
        humanRankedCode: humanRankedCode,
      ),
    ),
  );
  await tester.pump();
}

const _link = 'https://sheephead.club/?signIn=abc';

Future<void> _tapSignIn(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opening a sign-in link does not use it up: it waits for the '
      'player to tap Sign in', (tester) async {
    // Given
    final keeper = _FakeKeeper(null);

    // When
    await _home(tester, keeper, _link);
    await tester.pumpAndSettle();

    // Then
    expect(keeper.followed, isEmpty);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('a player who follows a sign-in link is told who they are '
      'signed in as', (tester) async {
    // Given
    final keeper = _FakeKeeper(null)..name.value = 'Ann';

    // When
    await _home(tester, keeper, _link);
    await _tapSignIn(tester);

    // Then
    expect(keeper.followed, [_link]);
    expect(find.text('Signed in as ann@example.com'), findsOneWidget);
    expect(find.byTooltip('ann@example.com'), findsOneWidget);
  });

  testWidgets('a player who declines leaves the link unused', (tester) async {
    // Given
    final keeper = _FakeKeeper(null);
    await _home(tester, keeper, _link);
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.text('Not here'));
    await tester.pumpAndSettle();

    // Then
    expect(keeper.followed, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a first sign-in asks what to call the player, any name they '
      'like', (tester) async {
    // Given
    final keeper = _FakeKeeper(null);
    await _home(tester, keeper, _link);
    await _tapSignIn(tester);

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
    final keeper = _FakeKeeper(null)..name.value = 'Ann';

    // When
    await _home(tester, keeper, _link);
    await _tapSignIn(tester);

    // Then
    expect(find.byKey(const Key('name-field')), findsNothing);
  });

  testWidgets('a stale sign-in link says to ask for a new one', (tester) async {
    // Given
    final keeper = _FakeKeeper(null)..outcome = SignInOutcome.refused;

    // When
    await _home(tester, keeper, _link);
    await _tapSignIn(tester);

    // Then
    expect(find.textContaining('Ask for a new one'), findsOneWidget);
    expect(find.byTooltip('Sign in'), findsOneWidget);
  });

  testWidgets('when the server cannot be reached, the player can tap Sign in '
      'again', (tester) async {
    // Given
    final keeper = _FakeKeeper(null)
      ..name.value = 'Ann'
      ..outcome = SignInOutcome.unreachable;
    await _home(tester, keeper, _link);
    await _tapSignIn(tester);
    expect(find.textContaining('Couldn\'t reach'), findsOneWidget);

    // When
    keeper.outcome = SignInOutcome.signedIn;
    await _tapSignIn(tester);

    // Then
    expect(find.text('Signed in as ann@example.com'), findsOneWidget);
  });

  testWidgets(
    'opened normally, the home screen says nothing about signing in',
    (tester) async {
      // When
      await _home(tester, _FakeKeeper(null), null);

      // Then
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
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

  testWidgets('the smaller choices line up in two even columns, the odd one '
      'out centred', (tester) async {
    // Given: a phone, signed in, so every choice shows
    await _home(tester, _FakeKeeper('ann@example.com'), null);
    tester.view.physicalSize = const Size(393, 852);
    await tester.pumpAndSettle();
    Offset at(String text) =>
        tester.getCenter(find.widgetWithText(TextButton, text));

    // Then
    for (final (left, right) in [
      ("Today's match", 'Tournament'),
      ('Ranked match', 'Ranked vs people'),
    ]) {
      expect(at(left).dy, at(right).dy);
      expect(at(left).dx + at(right).dx, closeTo(393, 1));
    }
    expect(at("Today's match").dx, at('Ranked match').dx);
    expect(at('Join with a code').dx, closeTo(393 / 2, 1));
    expect(tester.takeException(), isNull);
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
