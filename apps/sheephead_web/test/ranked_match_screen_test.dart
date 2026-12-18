import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/daily_match.dto.dart';
import 'package:sheephead_web/src/ranked_match.dto.dart';
import 'package:sheephead_web/src/ranked_match.interface.dart';
import 'package:sheephead_web/src/ranked_match_screen.dart';

class _FakeRanked implements IRankedMatch {
  _FakeRanked(
    this.hands, {
    this.isDown = false,
    this.left = const {},
    this.rating = const RankedRatingDto(
      hands: 0,
      perHand: 0,
      isProvisional: true,
    ),
  });

  final RankedRatingDto rating;

  /// Each finished hand's (points, ai).
  final List<(int, int)> hands;

  /// Which hands (from 0) the player left.
  final Set<int> left;
  final bool isDown;
  var plays = 0;

  @override
  Future<DailyTicketDto?> play(String session) async {
    plays++;
    return DailyTicketDto(
      code: 'T$plays',
      token: 'tok',
      seat: hands.length % 4,
      hand: hands.length + 1,
    );
  }

  @override
  Future<List<RankedStandingRowDto>?> standings(
    String session, {
    required bool allTime,
  }) async => const [];

  @override
  Future<RankedMatchDto?> match(String session) async => isDown
      ? null
      : RankedMatchDto(
          length: 20,
          rating: rating,
          hands: [
            for (final (i, (points, ai)) in hands.indexed)
              RankedHandDto(
                points: points,
                ai: ai,
                vsAi: points - ai - (left.contains(i) ? 3 : 0),
                hasLeft: left.contains(i),
              ),
          ],
        );
}

Future<void> _show(
  WidgetTester tester,
  _FakeRanked ranked, {
  Future<void> Function(DailyTicketDto ticket)? onPlay,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: RankedMatchScreen(
        ranked: ranked,
        session: 's1',
        onPlay: onPlay ?? (_) async {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new match offers its first hand', (tester) async {
    // When
    await _show(tester, _FakeRanked([]));

    // Then
    expect(find.text('Play hand 1 of 20'), findsOneWidget);
  });

  testWidgets('the running total against the AI leads, then each hand', (
    tester,
  ) async {
    // Given
    final ranked = _FakeRanked([(5, 2), (-2, -2), (0, 3)]);

    // When
    await _show(tester, ranked);

    // Then
    expect(find.text('±0 vs the AI'), findsOneWidget);
    expect(
      [
        for (final t in tester.widgetList<Text>(
          find.byKey(const Key('ranked-hand')),
        ))
          t.data,
      ],
      [
        'Hand 1 · 5 (AI 2) · +3',
        'Hand 2 · −2 (AI −2) · ±0',
        'Hand 3 · 0 (AI 3) · −3',
      ],
    );
    expect(find.text('Play hand 4 of 20'), findsOneWidget);
  });

  testWidgets('playing sits the player at the next hand, then shows how it '
      'went', (tester) async {
    // Given
    final ranked = _FakeRanked([]);
    DailyTicketDto? opened;
    await _show(
      tester,
      ranked,
      onPlay: (ticket) async {
        opened = ticket;
        ranked.hands.add((4, 1));
      },
    );

    // When
    await tester.tap(find.text('Play hand 1 of 20'));
    await tester.pumpAndSettle();

    // Then
    expect(opened?.hand, 1);
    expect(find.text('+3 vs the AI'), findsOneWidget);
    expect(find.text('Play hand 2 of 20'), findsOneWidget);
  });

  testWidgets('after the last hand the match is over, and a new one may '
      'start', (tester) async {
    // Given
    final ranked = _FakeRanked([for (var i = 0; i < 20; i++) (1, 0)]);

    // When
    await _show(tester, ranked);

    // Then
    expect(find.text('Match over: +20 vs the AI'), findsOneWidget);
    expect(find.text('Start a new match'), findsOneWidget);
  });

  testWidgets('a provisional rating says how many hands it is over', (
    tester,
  ) async {
    // When
    await _show(
      tester,
      _FakeRanked(
        [(1, 4)],
        rating: const RankedRatingDto(
          hands: 1,
          perHand: -3,
          isProvisional: true,
        ),
      ),
    );

    // Then
    expect(
      find.text('Rating −3.0 a hand · provisional, 1 of 100 hands'),
      findsOneWidget,
    );
  });

  testWidgets('a settled rating says how many hands it is over', (
    tester,
  ) async {
    // When
    await _show(
      tester,
      _FakeRanked(
        [(4, 4)],
        rating: const RankedRatingDto(
          hands: 250,
          perHand: 0.44,
          isProvisional: false,
        ),
      ),
    );

    // Then
    expect(find.text('Rating +0.4 a hand over 250 hands'), findsOneWidget);
  });

  testWidgets('before any hand there is no rating to show', (tester) async {
    // When
    await _show(tester, _FakeRanked([]));

    // Then
    expect(find.textContaining('Rating'), findsNothing);
  });

  testWidgets('the standings are a tap away', (tester) async {
    // Given
    await _show(tester, _FakeRanked([]));

    // When
    await tester.tap(find.byKey(const Key('ranked-standings')));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Ranked standings'), findsOneWidget);
  });

  testWidgets('a hand the player left says so', (tester) async {
    // When
    await _show(tester, _FakeRanked([(2, 1), (4, 4)], left: {1}));

    // Then
    expect(find.text('Hand 2 · 4 (AI 4) · −3 · left'), findsOneWidget);
  });

  testWidgets('when the server can\'t be asked, says so', (tester) async {
    // When
    await _show(tester, _FakeRanked([], isDown: true));

    // Then
    expect(find.text('Couldn\'t load your match.'), findsOneWidget);
  });

  testWidgets('a whole match fits a small phone without overflowing', (
    tester,
  ) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // When
    await _show(
      tester,
      _FakeRanked(
        [for (var i = 0; i < 20; i++) (-12, 9)],
        rating: const RankedRatingDto(
          hands: 99,
          perHand: -21,
          isProvisional: true,
        ),
      ),
    );

    // Then
    expect(tester.takeException(), isNull);
    expect(find.text('Start a new match'), findsOneWidget);
  });
}
