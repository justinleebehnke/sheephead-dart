import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/learner_book.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
import 'package:sheephead_web/src/training_screen.dart';
import 'package:sheephead_web/src/trump_fail_screen.dart';

class _FakeStore implements ISettingsStore {
  String? saved;

  @override
  String? load() => saved;

  @override
  void save(String json) => saved = json;
}

const _trump = TrumpEvaluator(TrumpOrders.spitzer);

ITrumpFailDrill _twoCards() => TrumpFailDrill(const [
  Card(Suit.clubs, Rank.queen),
  Card(Suit.hearts, Rank.ace),
], _trump);

Widget _app(LearnerBook book) => MaterialApp(
  home: TrainingScreen(
    book: book,
    openLesson: (id, onFinished) => TrumpFailScreen(
      drill: _twoCards(),
      again: _twoCards,
      rater: const StarRater(Duration(minutes: 5)),
      limit: const Duration(minutes: 5),
      onFinished: onFinished,
    ),
  ),
);

void main() {
  testWidgets('a new learner sorts the deck perfectly and opens lesson two', (
    tester,
  ) async {
    // Given
    final book = LearnerBook(_FakeStore(), [
      for (final l in trainingLessons) l.id,
    ], optional: optionalLessons);
    await tester.pumpWidget(_app(book));
    await tester.tap(find.text('Add a learner'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ann');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ann'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trump or fail'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.text('Trump'));
    await tester.pump();
    await tester.tap(find.text('Fail'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('★★★'), findsOneWidget);
    expect(book.isUnlocked('Ann', 'strength-fail'), isTrue);
  });

  testWidgets('the trump-or-fail drill fits on a small phone', (tester) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final book = LearnerBook(_FakeStore(), [
      for (final l in trainingLessons) l.id,
    ], optional: optionalLessons)..add('Ann');
    await tester.pumpWidget(_app(book));
    await tester.tap(find.text('Ann'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trump or fail'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.text('Fail'));
    await tester.pump();

    // Then
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed out, the sign-in note shows until it is skipped, '
      'and stays skipped', (tester) async {
    // Given
    final note = _FakeStore();
    Widget screen() => MaterialApp(
      home: TrainingScreen(
        book: LearnerBook(_FakeStore(), const []),
        openLesson: (id, onFinished) => const SizedBox(),
        signInNote: note,
      ),
    );
    await tester.pumpWidget(screen());
    final before = find.text('Keep progress on every device').evaluate().length;

    // When
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(screen());

    // Then
    expect(before, 1);
    expect(find.text('Keep progress on every device'), findsNothing);
  });

  testWidgets('with no note store (signed in), no sign-in note', (
    tester,
  ) async {
    // When
    await tester.pumpWidget(_app(LearnerBook(_FakeStore(), const [])));

    // Then
    expect(find.text('Keep progress on every device'), findsNothing);
  });
}
