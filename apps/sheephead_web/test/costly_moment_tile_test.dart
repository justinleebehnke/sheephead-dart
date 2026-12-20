import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/costly_moment_tile.dart';
import 'package:sheephead_web/src/daily_match.dto.dart';

const _me = PlayerId(1);

DailyMomentDto _moment(
  CommandDto played,
  CommandDto ai, {
  int trick = 0,
  List<Card> table = const [],
}) => DailyMomentDto(
  played: played,
  aiChoice: ai,
  points: -14,
  inHindsight: -1,
  summary: 'Pass',
  reasons: const ['Only two trump.', 'No fail ace.'],
  trick: trick,
  table: table,
);

const _nine = PlayCardCommandDto(
  playerId: _me,
  card: Card(Suit.diamonds, Rank.nine),
);
const _jack = PlayCardCommandDto(
  playerId: _me,
  card: Card(Suit.diamonds, Rank.jack),
);

Future<void> _tile(WidgetTester tester, DailyMomentDto moment) => tester
    .pumpWidget(MaterialApp(home: Scaffold(body: CostlyMomentTile(moment))));

void main() {
  testWidgets('says what the player did and what the AI did', (tester) async {
    // When
    await _tile(
      tester,
      _moment(const PickCommandDto(_me), const PassCommandDto(_me)),
    );

    // Then
    expect(
      find.text('Something to try: you picked, the AI passed.'),
      findsOneWidget,
    );
  });

  testWidgets('says what the AI\'s way would have scored instead', (
    tester,
  ) async {
    // When
    await _tile(
      tester,
      _moment(const PickCommandDto(_me), const PassCommandDto(_me)),
    );

    // Then
    expect(
      find.text('That one change would have scored −1 instead of −14.'),
      findsOneWidget,
    );
  });

  testWidgets('gives the AI\'s reasons', (tester) async {
    // When
    await _tile(
      tester,
      _moment(const PickCommandDto(_me), const PassCommandDto(_me)),
    );

    // Then
    expect(find.text('Only two trump. No fail ace.'), findsOneWidget);
  });

  testWidgets('names cards played and buried', (tester) async {
    // When
    await _tile(
      tester,
      _moment(
        const PlayCardCommandDto(
          playerId: _me,
          card: Card(Suit.hearts, Rank.ten),
        ),
        const PlayCardCommandDto(
          playerId: _me,
          card: Card(Suit.clubs, Rank.ace),
        ),
      ),
    );

    // Then
    expect(
      find.text('Something to try: you played 10♥, the AI played A♣.'),
      findsOneWidget,
    );
  });

  testWidgets('names a bury, and going alone', (tester) async {
    // When
    await _tile(
      tester,
      _moment(
        const BuryCommandDto(
          playerId: _me,
          cards: [Card(Suit.spades, Rank.king), Card(Suit.hearts, Rank.nine)],
          chop: true,
        ),
        const BuryCommandDto(
          playerId: _me,
          cards: [Card(Suit.spades, Rank.king), Card(Suit.spades, Rank.nine)],
          chop: false,
        ),
      ),
    );

    // Then
    expect(
      find.text(
        'Something to try: you buried K♠ 9♥ and went alone, '
        'the AI buried K♠ 9♠.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('names a steal and letting it go', (tester) async {
    // When
    await _tile(
      tester,
      _moment(const StealCommandDto(_me), const DeclineStealCommandDto(_me)),
    );

    // Then
    expect(
      find.text('Something to try: you stole the blind, the AI let it be.'),
      findsOneWidget,
    );
  });

  testWidgets('a moment without reasons shows none', (tester) async {
    // When
    await _tile(
      tester,
      const DailyMomentDto(
        played: PickCommandDto(_me),
        aiChoice: PassCommandDto(_me),
        points: -3,
        inHindsight: 0,
        summary: '',
        reasons: [],
      ),
    );

    // Then
    expect(
      find.text('That one change would have scored 0 instead of −3.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a card the player led names its trick', (tester) async {
    // When
    await _tile(tester, _moment(_nine, _jack, trick: 4));

    // Then
    expect(
      find.text('Trick 4, your lead: you played 9♦, the AI played J♦.'),
      findsOneWidget,
    );
  });

  testWidgets('a card played to a trick names the trick and the cards '
      'already on it', (tester) async {
    // When
    await _tile(
      tester,
      _moment(
        _nine,
        _jack,
        trick: 2,
        table: const [
          Card(Suit.hearts, Rank.jack),
          Card(Suit.diamonds, Rank.queen),
        ],
      ),
    );

    // Then
    expect(
      find.text('Trick 2, after J♥ Q♦: you played 9♦, the AI played J♦.'),
      findsOneWidget,
    );
  });
}
