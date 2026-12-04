import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/account_button.dart';
import 'package:sheephead_web/src/account_keeper.interface.dart';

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

void main() {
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
