import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/hand_review_screen.dart';

const _me = PlayerId(0);
const _q = Card(Suit.clubs, Rank.queen);
const _nine = Card(Suit.diamonds, Rank.nine);

/// Every hand of real games, the AI in every seat.
List<HandReviewDto> _reviews(GameConfig config, int seed) {
  const engines = EngineFactory();
  const ais = AiFactory();
  final session = RecordingSession(
    engines.createSession(config, engines.createShuffler(seed)),
  );
  final players = [
    for (var i = 0; i < config.seatCount; i++)
      ais.createPlayer(
        session,
        PlayerId(i),
        ais.createAi(AiKind.rules, config, seed: seed + i),
      ),
  ];
  players.forEach(session.addObserver);
  for (final p in players) {
    p.onChanged();
  }
  final reviewer = const HandReviewerFactory(ais).create(config);
  return [for (final h in session.finishedHands) reviewer.review(h)];
}

List<RevealedHandDto> _hands(List<Card> second) => [
  const RevealedHandDto(playerId: _me, cards: []),
  RevealedHandDto(playerId: const PlayerId(1), cards: second),
  const RevealedHandDto(playerId: PlayerId(2), cards: []),
  const RevealedHandDto(playerId: PlayerId(3), cards: []),
];

/// The deal, then player 1 playing the Q♣ where the AI would play the 9♦.
final _short = HandReviewDto(
  steps: [
    HandReviewStepDto(hands: _hands([_q, _nine]), dealerId: const PlayerId(3)),
    HandReviewStepDto(
      hands: _hands([_nine]),
      dealerId: const PlayerId(3),
      trick: const [PlayedCardDto(playerId: PlayerId(1), card: _q)],
      trickNumber: 1,
      move: const PlayCardCommandDto(playerId: PlayerId(1), card: _q),
      aiChoice: const PlayCardCommandDto(playerId: PlayerId(1), card: _nine),
      summary: 'Play the 9♦',
      reasons: const ['Keep your Q♣: it can still win a trick later.'],
    ),
  ],
);

Future<void> _show(
  WidgetTester tester,
  HandReviewDto review, {
  Size size = const Size(390, 700),
  void Function(int step)? onComment,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: HandReviewScreen(
        key: UniqueKey(),
        review: review,
        me: _me,
        nameOf: (id) => 'Player ${id.value}',
        onComment: onComment,
      ),
    ),
  );
}

void main() {
  testWidgets('it opens at the deal, with nothing before it', (tester) async {
    await _show(tester, _short);

    expect(find.text('Player 3 dealt.'), findsOneWidget);
    expect(find.byType(CardWidget), findsNWidgets(2));
    final back = find.widgetWithText(FilledButton, 'Back');
    expect(tester.widget<FilledButton>(back).onPressed, isNull);
  });

  testWidgets('Next shows what was played and what the AI would do; Back '
      'undoes it', (tester) async {
    // Given
    await _show(tester, _short);

    // When
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Player 1 played the Q♣.'), findsOneWidget);
    expect(find.text('Our AI would: Play the 9♦'), findsOneWidget);
    expect(find.textContaining('To Player 1: Keep your Q♣'), findsOneWidget);

    // When
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Player 3 dealt.'), findsOneWidget);
    expect(find.textContaining('Our AI'), findsNothing);
  });

  testWidgets('where the AI agrees, it says so and why', (tester) async {
    // Given
    final review = _reviews(GameConfig.daily(), 11).single;
    await _show(tester, review);

    // When
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Our AI agrees.'), findsOneWidget);
    expect(find.textContaining(review.steps[1].reasons.first), findsOneWidget);
  });

  testWidgets('at the end, Done closes the review', (tester) async {
    // Given
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HandReviewScreen(
                  review: _short,
                  me: _me,
                  nameOf: (id) => '$id',
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a comment is about the step on screen; without anywhere to '
      'send it, none is offered', (tester) async {
    // Given
    final about = <int>[];
    await _show(tester, _short, onComment: about.add);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // When
    await tester.tap(find.text('Comment'));

    // Then
    expect(about, [1]);
    await _show(tester, _short);
    expect(find.text('Comment'), findsNothing);
  });

  for (final size in const [Size(320, 480), Size(320, 568), Size(430, 932)]) {
    testWidgets('every step fits ${size.width.toInt()}×${size.height.toInt()} '
        'and nothing on the table overlaps', (tester) async {
      final all = [
        ..._reviews(GameConfig.daily(), 11),
        ..._reviews(
          GameConfig.spitzer4(roundsPerGame: 1, seatCount: 5),
          5,
        ).take(2),
        ..._reviews(
          GameConfig.spitzer4(
            roundsPerGame: 1,
            isLastTrickAutoPlayed: true,
            isAutoLayDown: true,
          ),
          5,
        ).take(1),
      ];
      for (final review in all) {
        await _show(tester, review, size: size, onComment: (_) {});
        for (var i = 0; i < review.steps.length; i++) {
          expect(tester.takeException(), isNull, reason: 'step $i');
          final cards = [
            for (final e in find.byType(CardWidget).evaluate())
              (e.renderObject! as RenderBox).localToGlobal(Offset.zero) &
                  (e.renderObject! as RenderBox).size,
          ];
          for (final (a, r) in cards.indexed) {
            expect(r.left >= 0 && r.right <= size.width, isTrue);
            for (final other in cards.skip(a + 1)) {
              expect(
                r.deflate(0.5).overlaps(other.deflate(0.5)),
                isFalse,
                reason: 'step $i',
              );
            }
          }
          if (i < review.steps.length - 1) {
            await tester.tap(find.text('Next'));
            await tester.pump();
          }
        }
        expect(find.text('Done'), findsOneWidget);
      }
    });
  }
}
