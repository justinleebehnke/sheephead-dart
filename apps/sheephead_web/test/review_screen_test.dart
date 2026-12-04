import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/review_screen.dart';
import 'package:sheephead_web/src/scenario_review.dto.dart';
import 'package:sheephead_web/src/scenario_review.interface.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;
  @override
  void remember(String code, String token) {}
}

/// Seed 104 from seat 1, the first to pick, where the AI passes: one
/// scenario, then none.
class _FakeReview implements IScenarioReview {
  var left = 1;
  CommandDto? choice;
  String? opinion;
  String? note;

  @override
  Future<ScenarioTicketDto?> next(String session) async => left-- > 0
      ? const ScenarioTicketDto(
          seed: 104,
          seat: 1,
          decision: 0,
          aiChoice: PassCommandDto(PlayerId(1)),
        )
      : null;

  @override
  Future<ScenarioOutcomeDto?> answer(
    String session,
    ScenarioTicketDto ticket, {
    required CommandDto choice,
    required String opinion,
    required String note,
  }) async {
    this.choice = choice;
    this.opinion = opinion;
    this.note = note;
    return const ScenarioOutcomeDto(
      better: PickCommandDto(PlayerId(1)),
      aiPoints: -1,
      betterPoints: 17,
    );
  }
}

final _games = GameFactory(Uri.parse('http://unused.invalid'), _NoSeats());

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

void main() {
  Future<_FakeReview> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final review = _FakeReview();
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewScreen(review: review, session: 's1', open: _games.review),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const Key('review-start')));
    await _settle(tester);
    return review;
  }

  testWidgets('once the reviewer decides, the AI\'s choice is shown, but '
      'not what it cost', (tester) async {
    // Given
    await open(tester);

    // When
    await tester.tap(find.text('Pick'));
    await _settle(tester);

    // Then
    expect(
      find.text('You chose to pick. Our AI chose to pass.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('review-impact')), findsNothing);
  });

  testWidgets('the reviewer\'s choice, opinion and note are sent, and only '
      'then is the cost told', (tester) async {
    // Given
    final review = await open(tester);
    await tester.tap(find.text('Pick'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('opinion-wrong')));
    await tester.enterText(
      find.byKey(const Key('review-note')),
      'First to pick with that hand',
    );
    await tester.pump();

    // When
    await tester.tap(find.byKey(const Key('review-submit')));
    await _settle(tester);

    // Then
    expect(review.choice, isA<PickCommandDto>());
    expect(review.opinion, 'wrong');
    expect(review.note, 'First to pick with that hand');
    expect(find.textContaining('18-point difference'), findsOneWidget);
  });

  testWidgets('choosing as the AI did asks whether the reviewer agrees', (
    tester,
  ) async {
    // Given
    await open(tester);

    // When
    await tester.tap(find.text('Pass'));
    await _settle(tester);

    // Then
    expect(find.byKey(const Key('opinion-agree')), findsOneWidget);
    expect(find.byKey(const Key('opinion-wrong')), findsNothing);
  });

  testWidgets('after the cost, the next hand is asked for', (tester) async {
    // Given
    final review = await open(tester);
    await tester.tap(find.text('Pick'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('opinion-luck')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('review-submit')));
    await _settle(tester);

    // When
    await tester.tap(find.byKey(const Key('review-next')));
    await _settle(tester);

    // Then: the fake had only one, so none is left
    expect(review.left, lessThan(0));
    expect(find.byKey(const Key('review-none-left')), findsOneWidget);
  });

  testWidgets('with nothing left to review, the reviewer is thanked', (
    tester,
  ) async {
    // Given
    final review = _FakeReview()..left = 0;

    // When
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewScreen(review: review, session: 's1', open: _games.review),
      ),
    );
    await _settle(tester);

    // Then
    expect(find.byKey(const Key('review-none-left')), findsOneWidget);
  });
}
