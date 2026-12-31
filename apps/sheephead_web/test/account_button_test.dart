import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/account_button.dart';
import 'package:sheephead_web/src/account_keeper.interface.dart';
import 'package:sheephead_web/src/sign_in_outcome.dart';

class _FakeKeeper implements IAccountKeeper {
  @override
  final ValueNotifier<String?> name = ValueNotifier(null);
  var refusesNames = false;
  @override
  Future<bool> chooseName(String name) async {
    if (refusesNames) return false;
    this.name.value = name;
    return true;
  }

  _FakeKeeper([String? email]) : _email = ValueNotifier(email);
  final ValueNotifier<String?> _email;
  final asked = <String>[];

  /// What following a link does, and the links followed.
  var outcome = SignInOutcome.signedIn;
  final followed = <String>[];
  @override
  Future<SignInOutcome> follow(String link) async {
    followed.add(link);
    if (outcome == SignInOutcome.signedIn) _email.value = 'ann@example.com';
    return outcome;
  }

  var sends = true;

  @override
  ValueListenable<String?> get email => _email;

  @override
  Future<bool> requestLink(String email) async {
    asked.add(email);
    return sends;
  }

  @override
  String? get session => null;
  @override
  void signOut() => _email.value = null;
}

Future<void> _bar(WidgetTester tester, IAccountKeeper keeper) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(appBar: AppBar(actions: [AccountButton(keeper)])),
      ),
    );

/// Opens the sign-in box's place for a link and pastes [link] there.
Future<void> _paste(WidgetTester tester, String link) async {
  await tester.tap(find.byTooltip('Sign in'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('I have a link'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('pasted-link')), link);
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a player whose email opens in another browser pastes the link '
      'to sign in here', (tester) async {
    // Given
    final keeper = _FakeKeeper()..name.value = 'Ann';
    await _bar(tester, keeper);

    // When
    await _paste(tester, 'https://sheephead.club/?signIn=abc');

    // Then
    expect(keeper.followed, ['https://sheephead.club/?signIn=abc']);
    expect(find.text('Signed in as ann@example.com'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a first sign-in by pasted link asks what to call the player', (
    tester,
  ) async {
    // Given
    await _bar(tester, _FakeKeeper());

    // When
    await _paste(tester, 'https://sheephead.club/?signIn=abc');

    // Then
    expect(find.byKey(const Key('name-field')), findsOneWidget);
  });

  testWidgets('right after asking for a link, the player can paste it', (
    tester,
  ) async {
    // Given
    await _bar(tester, _FakeKeeper());
    await tester.tap(find.byTooltip('Sign in'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(find.byType(TextField), 'ann@example.com');
    await tester.tap(find.text('Email me a link'));
    await tester.pumpAndSettle();

    // Then
    expect(find.byKey(const Key('pasted-link')), findsOneWidget);
  });

  testWidgets('a pasted link that was used says so and can be replaced', (
    tester,
  ) async {
    // Given
    final keeper = _FakeKeeper()..outcome = SignInOutcome.refused;
    await _bar(tester, keeper);

    // When
    await _paste(tester, 'https://sheephead.club/?signIn=old');

    // Then
    expect(find.textContaining('expired or was used'), findsOneWidget);
    expect(find.byKey(const Key('pasted-link')), findsOneWidget);
  });

  testWidgets('pasted text that is no sign-in link says what to paste', (
    tester,
  ) async {
    // Given
    final keeper = _FakeKeeper()..outcome = SignInOutcome.notALink;
    await _bar(tester, keeper);

    // When
    await _paste(tester, 'hello');

    // Then
    expect(find.textContaining('isn\'t a sign-in link'), findsOneWidget);
  });

  testWidgets('the sign-in box fits a small phone', (tester) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keeper = _FakeKeeper()..outcome = SignInOutcome.refused;
    await _bar(tester, keeper);

    // When
    await _paste(tester, 'https://sheephead.club/?signIn=old');

    // Then
    expect(tester.takeException(), isNull);
  });

  testWidgets('a player signs in by asking for a link to their email', (
    tester,
  ) async {
    // Given
    final keeper = _FakeKeeper();
    await _bar(tester, keeper);

    // When
    await tester.tap(find.byTooltip('Sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ann@example.com');
    await tester.tap(find.text('Email me a link'));
    await tester.pumpAndSettle();

    // Then
    expect(keeper.asked, ['ann@example.com']);
    expect(find.textContaining('Check your email'), findsOneWidget);
  });

  testWidgets('when no link can be sent, the player is told to try again', (
    tester,
  ) async {
    // Given
    final keeper = _FakeKeeper()..sends = false;
    await _bar(tester, keeper);

    // When
    await tester.tap(find.byTooltip('Sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ann@example');
    await tester.tap(find.text('Email me a link'));
    await tester.pumpAndSettle();

    // Then
    expect(find.textContaining('try again'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('a signed-in player sees their email and can sign out', (
    tester,
  ) async {
    // Given
    final keeper = _FakeKeeper('ann@example.com');
    await _bar(tester, keeper);

    // When
    await tester.tap(find.byTooltip('ann@example.com'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    // Then
    expect(keeper.email.value, isNull);
    expect(find.byTooltip('Sign in'), findsOneWidget);
  });

  testWidgets('a signed-in player sees their name, and can change it', (
    tester,
  ) async {
    // Given
    final keeper = _FakeKeeper('ann@example.com')..name.value = 'Ann';
    await _bar(tester, keeper);

    // When
    await tester.tap(find.byTooltip('ann@example.com'));
    await tester.pumpAndSettle();
    expect(find.text('Ann'), findsOneWidget);
    await tester.tap(find.text('Change name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Annie');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Then
    expect(keeper.name.value, 'Annie');
  });

  testWidgets('a name the server refuses keeps the dialog open, saying why', (
    tester,
  ) async {
    // Given
    final keeper = _FakeKeeper('ann@example.com')..refusesNames = true;
    await _bar(tester, keeper);
    await tester.tap(find.byTooltip('ann@example.com'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change name'));
    await tester.pumpAndSettle();

    // When
    await tester.enterText(find.byKey(const Key('name-field')), 'A');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Then
    expect(find.textContaining('2 to 20'), findsOneWidget);
    expect(find.byKey(const Key('name-field')), findsOneWidget);
  });
}
