@TestOn('vm')
library;

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/trick_center.dart';

Future<void> _show(WidgetTester tester, TrickCenter center) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SizedBox(width: 400, height: 400, child: center)),
      ),
    );

const _ace = Card(Suit.clubs, Rank.ace);
const _ten = Card(Suit.clubs, Rank.ten);

const _king = Card(Suit.clubs, Rank.king);
const _nine = Card(Suit.clubs, Rank.nine);

void main() {
  testWidgets('on a big screen the cards stay a cross, around the table, '
      'and never grow huge', (tester) async {
    // Given
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 900,
              height: 300,
              child: TrickCenter(
                cards: {
                  TableSide.me: _ace,
                  TableSide.left: _ten,
                  TableSide.across: _king,
                  TableSide.right: _nine,
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // When
    Rect at(String side) => tester.getRect(find.byKey(Key('played-$side')));

    // Then
    expect(at('me').width, lessThanOrEqualTo(120));
    expect(at('across').center.dx, closeTo(at('me').center.dx, 0.5));
    expect(at('left').center.dy, closeTo(at('right').center.dy, 0.5));
  });

  testWidgets('in a wide, short space the cards stagger, so they are '
      'bigger than a cross allows, yet never touch and stay toward their '
      'players', (tester) async {
    // Given: 100 high, so a cross allows cards 100 / (1.4 × 2.2) ≈ 32 wide
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 650,
              height: 100,
              child: TrickCenter(
                cards: {
                  TableSide.me: _ace,
                  TableSide.left: _ten,
                  TableSide.across: _king,
                  TableSide.right: _nine,
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // When
    Rect at(String side) => tester.getRect(find.byKey(Key('played-$side')));
    final sides = ['me', 'left', 'across', 'right'];

    // Then
    expect(at('me').width, greaterThan(45));
    for (final a in sides) {
      for (final b in sides) {
        if (a != b) {
          expect(at(a).overlaps(at(b)), isFalse, reason: '$a touches $b');
        }
      }
    }
    expect(at('left').center.dx, lessThan(at('me').center.dx));
    expect(at('right').center.dx, greaterThan(at('across').center.dx));
    expect(at('across').center.dy, lessThan(at('me').center.dy));
  });

  testWidgets('each played card rests in front of the player who played it', (
    tester,
  ) async {
    // When
    await _show(
      tester,
      const TrickCenter(cards: {TableSide.me: _ace, TableSide.across: _ten}),
    );
    await tester.pumpAndSettle();

    // Then
    final mine = tester.getCenter(find.byKey(const Key('played-me')));
    final across = tester.getCenter(find.byKey(const Key('played-across')));
    expect(mine.dy, greaterThan(200));
    expect(across.dy, lessThan(200));
  });

  testWidgets('a played card slides in from its player\'s side', (
    tester,
  ) async {
    // Given
    await _show(tester, const TrickCenter(cards: {}));

    // When
    await _show(tester, const TrickCenter(cards: {TableSide.left: _ace}));
    await tester.pump(const Duration(milliseconds: 50));
    final moving = tester.getCenter(find.byKey(const Key('played-left'))).dx;
    await tester.pumpAndSettle();
    final resting = tester.getCenter(find.byKey(const Key('played-left'))).dx;

    // Then
    expect(moving, lessThan(resting));
  });

  testWidgets('a finished trick goes off toward whoever took it', (
    tester,
  ) async {
    // Given
    await _show(
      tester,
      const TrickCenter(cards: {TableSide.me: _ace, TableSide.right: _ten}),
    );
    await tester.pumpAndSettle();
    final before = tester.getCenter(find.byKey(const Key('played-me'))).dx;

    // When
    await _show(
      tester,
      const TrickCenter(
        cards: {TableSide.me: _ace, TableSide.right: _ten},
        winner: TableSide.right,
        sweepAfter: Duration(milliseconds: 100),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    // Then
    final after = tester.getCenter(find.byKey(const Key('played-me'))).dx;
    expect(after, greaterThan(before));
  });

  testWidgets('the blind waits face down while players pick', (tester) async {
    // When
    await _show(tester, const TrickCenter(cards: {}, isBlindShown: true));

    // Then
    expect(find.byKey(const Key('blind-card')), findsNWidgets(2));
  });

  testWidgets('a finished trick stays in place for the player\'s chosen '
      'time before it goes', (tester) async {
    // Given
    const cards = {TableSide.me: _ace, TableSide.right: _ten};
    await _show(tester, const TrickCenter(cards: cards));
    await tester.pumpAndSettle();
    final resting = tester.getCenter(find.byKey(const Key('played-me')));

    // When
    await _show(
      tester,
      const TrickCenter(
        cards: cards,
        winner: TableSide.right,
        sweepAfter: Duration(seconds: 8),
      ),
    );
    await tester.pump(const Duration(seconds: 7));

    // Then
    expect(tester.getCenter(find.byKey(const Key('played-me'))), resting);
    await tester.pump(const Duration(seconds: 2));
    expect(
      tester.getCenter(find.byKey(const Key('played-me'))).dx,
      greaterThan(resting.dx),
    );
  });

  testWidgets('a trick kept until the player taps never sweeps by itself', (
    tester,
  ) async {
    // Given
    const cards = {TableSide.me: _ace, TableSide.right: _ten};
    await _show(tester, const TrickCenter(cards: cards));
    await tester.pumpAndSettle();
    final resting = tester.getCenter(find.byKey(const Key('played-me')));

    // When
    await _show(
      tester,
      const TrickCenter(cards: cards, winner: TableSide.right),
    );
    await tester.pump(const Duration(seconds: 30));

    // Then
    expect(tester.getCenter(find.byKey(const Key('played-me'))), resting);
  });

  testWidgets('a card already played stays put when the next is played', (
    tester,
  ) async {
    // Given
    await _show(tester, const TrickCenter(cards: {TableSide.left: _ace}));
    await tester.pumpAndSettle();
    final resting = tester.getCenter(find.byKey(const Key('played-left')));

    // When
    await _show(
      tester,
      const TrickCenter(cards: {TableSide.me: _ten, TableSide.left: _ace}),
    );
    await tester.pump(const Duration(milliseconds: 50));

    // Then
    expect(tester.getCenter(find.byKey(const Key('played-left'))), resting);
  });

  testWidgets('the cards do not slide in again when the trick is won', (
    tester,
  ) async {
    // Given
    const cards = {TableSide.me: _ace, TableSide.left: _ten};
    await _show(tester, const TrickCenter(cards: cards));
    await tester.pumpAndSettle();
    final resting = tester.getCenter(find.byKey(const Key('played-left')));

    // When
    await _show(
      tester,
      const TrickCenter(
        cards: cards,
        winner: TableSide.me,
        sweepAfter: Duration(seconds: 8),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    // Then
    expect(tester.getCenter(find.byKey(const Key('played-left'))), resting);
  });
}
