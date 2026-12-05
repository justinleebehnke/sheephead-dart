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
  var decision = 0;
  CommandDto? choice;
  String? opinion;
  String? note;

  @override
  Future<ScenarioTicketDto?> next(String session) async => left-- > 0
      ? ScenarioTicketDto(
          seed: 104,
          seat: 1,
          decision: decision,
          aiChoice: const PassCommandDto(PlayerId(1)),
        )
      : null;

  @override
  Future<List<AnsweredScenarioDto>?> mine(String session) async => const [];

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

  testWidgets('the table is grayed while the hand plays out, and in colour '
      'once it is the reviewer\'s turn', (tester) async {
    // Given: seed 104 from seat 1: the AI passes, then the reviewer plays
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final review = _FakeReview()..decision = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewScreen(review: review, session: 's1', open: _games.review),
      ),
    );
    await tester.pump();
    await tester.pump();
    final watching = find.byKey(const Key('review-watching')).evaluate().length;

    // When
    await _settle(tester);
    await tester.tap(find.byKey(const Key('review-start')));
    for (var i = 0; i < 6; i++) {
      await _settle(tester);
    }

    // Then
    expect(watching, 1);
    expect(find.byKey(const Key('review-watching')), findsNothing);
  });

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
    await tester.tap(find.byKey(const Key('opinion-mine')));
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
    expect(review.opinion, 'mine');
    expect(review.note, 'First to pick with that hand');
    expect(find.textContaining('18-point difference'), findsOneWidget);
  });

  testWidgets('the note box stays above the phone\'s keyboard', (tester) async {
    // Given
    await open(tester);
    await tester.tap(find.text('Pick'));
    await _settle(tester);

    // When: a 600-pixel keyboard opens
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.pump();

    // Then
    final note = tester.getRect(find.byKey(const Key('review-note')));
    expect(note.bottom, lessThanOrEqualTo(1600 - 600));
  });

  testWidgets('the note is a roomy box that takes a long, many-line '
      'answer', (tester) async {
    // Given
    final review = await open(tester);
    await tester.tap(find.text('Pick'));
    await _settle(tester);
    final long = List.filled(
      40,
      'The passes said the blind was rich.\n',
    ).join();
    await tester.tap(find.byKey(const Key('opinion-mine')));

    // When
    await tester.enterText(find.byKey(const Key('review-note')), long);
    await tester.pump();
    final note = tester.widget<TextField>(find.byKey(const Key('review-note')));
    await tester.tap(find.byKey(const Key('review-submit')));
    await _settle(tester);

    // Then
    expect(note.minLines, greaterThanOrEqualTo(3));
    expect(review.note, long.trim());
  });

  testWidgets('on a small phone with the keyboard up, the long note still '
      'fits: the panel scrolls rather than overflowing', (tester) async {
    // Given
    final review = await open(tester);
    await tester.tap(find.text('Pick'));
    await _settle(tester);
    await tester.enterText(
      find.byKey(const Key('review-note')),
      List.filled(12, 'line').join('\n'),
    );

    // When: an iPhone SE with its keyboard open
    tester.view.physicalSize = const Size(375, 667);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pump();

    // Then
    expect(review.note, isNull);
    expect(tester.takeException(), isNull);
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
    expect(find.byKey(const Key('opinion-mine')), findsNothing);
  });

  testWidgets('after the cost, the next hand is asked for', (tester) async {
    // Given
    final review = await open(tester);
    await tester.tap(find.text('Pick'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('opinion-ai')));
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

  testWidgets('hands come five at a time: after the fifth, the reviewer may '
      'stop or review five more', (tester) async {
    // Given
    final review = await open(tester);
    review.left = 10;
    Future<void> answer() async {
      await tester.tap(find.text('Pick'));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('opinion-unsure')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('review-submit')));
      await _settle(tester);
    }

    Future<void> next() async {
      await tester.tap(find.byKey(const Key('review-next')));
      await _settle(tester);
    }

    await answer();
    await next();
    await answer();
    await next();
    await answer();
    await next();
    await answer();
    final fourth = find.text('Next hand').evaluate().length;
    await next();

    // When
    await answer();

    // Then
    expect(fourth, 1);
    expect(find.text('Review 5 more'), findsOneWidget);
    expect(find.textContaining('Every answer is saved'), findsOneWidget);
  });

  testWidgets('thinking again about a hand: no introduction, the hand '
      'replays, the last opinion and note are filled in, and the new answer '
      'is sent', (tester) async {
    // Given
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final review = _FakeReview()..left = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewScreen(
          review: review,
          session: 's1',
          open: _games.review,
          revisit: const AnsweredScenarioDto(
            ticket: ScenarioTicketDto(
              seed: 104,
              seat: 1,
              decision: 0,
              aiChoice: PassCommandDto(PlayerId(1)),
            ),
            choice: PickCommandDto(PlayerId(1)),
            opinion: 'unsure',
            note: 'Hard to say.',
            at: '2026-12-04T10:00:00.000Z',
          ),
        ),
      ),
    );
    await _settle(tester);
    final intro = find.byKey(const Key('review-start')).evaluate().length;
    await tester.tap(find.text('Pick'));
    await _settle(tester);
    final note = tester.widget<TextField>(find.byKey(const Key('review-note')));
    final last = note.controller!.text;
    await tester.tap(find.byKey(const Key('opinion-mine')));
    await tester.pump();

    // When
    await tester.tap(find.byKey(const Key('review-submit')));
    await _settle(tester);

    // Then
    expect(intro, 0);
    expect(last, 'Hard to say.');
    expect(review.opinion, 'mine');
    expect(review.note, 'Hard to say.');
    expect(find.byKey(const Key('review-back')), findsOneWidget);
    expect(find.byKey(const Key('review-next')), findsNothing);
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
