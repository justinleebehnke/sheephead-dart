import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/my_answers_screen.dart';
import 'package:sheephead_web/src/scenario_review.dto.dart';
import 'package:sheephead_web/src/scenario_review.interface.dart';

const _answered = AnsweredScenarioDto(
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
);

class _FakeReview implements IScenarioReview {
  List<AnsweredScenarioDto>? answers = const [_answered];

  @override
  Future<List<AnsweredScenarioDto>?> mine(String session) async => answers;

  @override
  Future<ScenarioTicketDto?> next(String session) async => null;

  @override
  Future<ScenarioOutcomeDto?> answer(
    String session,
    ScenarioTicketDto ticket, {
    required CommandDto choice,
    required String opinion,
    required String note,
  }) async => null;
}

void main() {
  Future<List<AnsweredScenarioDto>> show(
    WidgetTester tester,
    _FakeReview review,
  ) async {
    final opened = <AnsweredScenarioDto>[];
    await tester.pumpWidget(
      MaterialApp(
        home: MyAnswersScreen(
          review: review,
          session: 's1',
          revisit: (a) async => opened.add(a),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('each hand the player reviewed is listed with what they '
      'chose, the AI\'s choice, their opinion and note', (tester) async {
    // When
    await show(tester, _FakeReview());

    // Then
    expect(find.textContaining('You: pick · AI: pass'), findsOneWidget);
    expect(find.textContaining('Can\'t tell'), findsOneWidget);
    expect(find.textContaining('Hard to say.'), findsOneWidget);
  });

  testWidgets('tapping a hand opens it to think again', (tester) async {
    // Given
    final opened = await show(tester, _FakeReview());

    // When
    await tester.tap(find.textContaining('You: pick'));
    await tester.pumpAndSettle();

    // Then
    expect(opened, [_answered]);
  });

  testWidgets('with no hands reviewed yet, the player is told so', (
    tester,
  ) async {
    // When
    await show(tester, _FakeReview()..answers = const []);

    // Then
    expect(find.byKey(const Key('answers-none')), findsOneWidget);
  });

  testWidgets('when the answers can\'t be fetched, the player is told so', (
    tester,
  ) async {
    // When
    await show(tester, _FakeReview()..answers = null);

    // Then
    expect(find.byKey(const Key('answers-error')), findsOneWidget);
  });
}
