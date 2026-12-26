import 'dart:math';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/choice_screen.dart';
import 'package:sheephead_web/src/game_factory.dart';
import 'package:sheephead_web/src/seat_store.interface.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
import 'package:sheephead_web/src/training_gate.dart';
import 'package:sheephead_web/src/training_screen.dart';

const ChoiceQuestion _chop = (
  rows: [],
  prompt: 'You picked and you hold the J♦. Can you chop?',
  options: ['Yes', 'No'],
  answers: {1},
  why: 'There is no partner to cut off.',
);

const ChoiceQuestion _lead = (
  rows: [
    (
      label: 'Your hand',
      cards: [Card(Suit.clubs, Rank.queen), Card(Suit.hearts, Rank.ace)],
    ),
  ],
  prompt: 'You picked. What would you lead?',
  options: ['Q♣', 'A♥'],
  answers: {0},
  why: 'The picker leads trump.',
);

class _FakeMaker implements IChoiceQuestionMaker {
  _FakeMaker(this.question);
  final ChoiceQuestion question;

  @override
  List<ChoiceQuestion> make(int count) => List.filled(count, question);
}

Future<List<int>> _show(
  WidgetTester tester,
  IChoiceDrill Function() drill, {
  bool isJudgement = false,
  String tip = 'A tip',
}) async {
  final earned = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      home: ChoiceScreen(
        title: 'Lesson',
        tip: tip,
        drill: drill(),
        again: drill,
        rater: isJudgement
            ? const AgreementRater(2)
            : const StarRater(Duration(minutes: 5)),
        limit: isJudgement ? null : const Duration(minutes: 5),
        isJudgement: isJudgement,
        onFinished: earned.add,
      ),
    ),
  );
  return earned;
}

class _NoSeats implements ISeatStore {
  @override
  String? tokenFor(String code) => null;
  @override
  void remember(String code, String token) {}
}

class _NoSettings implements ISettingsStore {
  @override
  String? load() => null;
  @override
  void save(String json) {}
}

/// The id of [lesson] on the training path: its name in kebab case, but
/// for two.
String _id(ChoiceLesson lesson) => switch (lesson) {
  ChoiceLesson.scoringPerDefender => 'scoring-defender',
  ChoiceLesson.scoringTwoVsTwo => 'scoring-2v2',
  _ => lesson.name.replaceAllMapped(
    RegExp('[A-Z]'),
    (m) => '-${m[0]!.toLowerCase()}',
  ),
};

/// The tip the app really shows above [lesson].
String _tip(ChoiceLesson lesson) {
  final gate =
      GameFactory(
            Uri.parse('http://unused.invalid'),
            _NoSeats(),
          ).training(_NoSettings())
          as TrainingGate;
  final path = gate.child() as TrainingScreen;
  return (path.openLesson(_id(lesson), (_) {}) as ChoiceScreen).tip;
}

IChoiceDrill _one(ChoiceQuestion q) => ChoiceDrill(_FakeMaker(q), 1);

void main() {
  testWidgets('the right option earns three stars', (tester) async {
    // Given
    final earned = await _show(tester, () => _one(_chop));

    // When
    await tester.tap(find.text('No'));
    await tester.pump(const Duration(seconds: 1));

    // Then
    expect(earned, [3]);
  });

  testWidgets('a wrong option shows the right one and why', (tester) async {
    // Given
    await _show(tester, () => _one(_chop));

    // When
    await tester.tap(find.text('Yes'));
    await tester.pump();

    // Then
    expect(find.text('There is no partner to cut off.'), findsOneWidget);
  });

  testWidgets('options that are cards are tapped as cards', (tester) async {
    // Given
    final earned = await _show(tester, () => _one(_lead));

    // When
    await tester.tap(
      find.byWidgetPredicate((w) => w is CardWidget && w.card.label == 'Q♣'),
    );
    await tester.pump(const Duration(seconds: 1));

    // Then
    expect(earned, [3]);
  });

  testWidgets('a judgement speaks of our AI and always says why', (
    tester,
  ) async {
    // Given
    await _show(tester, () => _one(_chop), isJudgement: true);

    // When
    await tester.tap(find.text('No'));
    await tester.pump();

    // Then
    expect(
      (
        find.text('Same as our AI: No.').evaluate().length,
        find.text('There is no partner to cut off.').evaluate().length,
      ),
      (1, 1),
    );
  });

  for (final lesson in ChoiceLesson.values) {
    testWidgets('a missed $lesson question fits on a small phone', (
      tester,
    ) async {
      // Given
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final all = const TrainingFactory().choice(
        GameConfig.spitzer4(),
        RandomShuffler(Random(1)),
        lesson,
      );
      final questions = <ChoiceQuestion>[];
      for (var q = all.current; q != null; q = all.current) {
        questions.add(q);
        all.answer(0);
      }
      // The busiest: the most rows of cards, then the most text.
      int busy(ChoiceQuestion q) =>
          q.rows.length * 1000 +
          q.prompt.length +
          q.why.length +
          q.options.join().length;
      final q = questions.reduce((a, b) => busy(a) >= busy(b) ? a : b);
      await _show(tester, () => _one(q), tip: _tip(lesson));
      final wrong = List.generate(
        q.options.length,
        (i) => i,
      ).firstWhere((i) => !q.answers.contains(i));

      // When
      final asCard = find.byWidgetPredicate(
        (w) => w is CardWidget && w.card.label == q.options[wrong],
      );
      await tester.tap(
        asCard.evaluate().isNotEmpty
            ? asCard.last
            : find.text(q.options[wrong]),
      );
      await tester.pump();

      // Then
      expect(tester.takeException(), isNull);
    });
  }
}
