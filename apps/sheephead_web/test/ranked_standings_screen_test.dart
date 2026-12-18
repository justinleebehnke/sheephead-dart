import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/daily_match.dto.dart';
import 'package:sheephead_web/src/ranked_match.dto.dart';
import 'package:sheephead_web/src/ranked_match.interface.dart';
import 'package:sheephead_web/src/ranked_standings_screen.dart';

class _FakeRanked implements IRankedMatch {
  _FakeRanked({this.week = const [], this.allTime = const []});

  final List<RankedStandingRowDto>? week;
  final List<RankedStandingRowDto>? allTime;

  @override
  Future<List<RankedStandingRowDto>?> standings(
    String session, {
    required bool allTime,
  }) async => allTime ? this.allTime : week;

  @override
  Future<DailyTicketDto?> play(String session) async => null;

  @override
  Future<RankedMatchDto?> match(String session) async => null;
}

const _bo = RankedStandingRowDto(
  place: 1,
  name: 'Bo',
  hands: 20,
  perHand: 1.54,
  isMe: false,
);
const _ann = RankedStandingRowDto(
  place: 2,
  name: 'Ann',
  hands: 140,
  perHand: -0.25,
  isMe: true,
);

Future<void> _show(WidgetTester tester, _FakeRanked ranked) async {
  await tester.pumpWidget(
    MaterialApp(
      home: RankedStandingsScreen(ranked: ranked, session: 's1'),
    ),
  );
  await tester.pumpAndSettle();
}

List<String?> _rows(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(
    find.byKey(const Key('ranked-standing-row')),
  ))
    t.data,
];

void main() {
  testWidgets('this week\'s standings show first, each player\'s place, '
      'name, average a hand and hands', (tester) async {
    // When
    await _show(tester, _FakeRanked(week: [_bo, _ann]));

    // Then
    expect(_rows(tester), [
      '1. Bo · +1.5 a hand · 20 hands',
      '2. Ann · −0.3 a hand · 140 hands',
    ]);
  });

  testWidgets('all time shows each player\'s rating', (tester) async {
    // Given
    await _show(tester, _FakeRanked(week: [_bo], allTime: [_ann]));

    // When
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();

    // Then
    expect(_rows(tester), ['2. Ann · −0.3 a hand · 140 hands']);
  });

  testWidgets('with no one placed this week, says how to be', (tester) async {
    // When
    await _show(tester, _FakeRanked());

    // Then
    expect(find.text('Finish 20 hands this week to be placed.'), findsOne);
  });

  testWidgets('with no one placed all time, says how to be', (tester) async {
    // Given
    await _show(tester, _FakeRanked());

    // When
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Play 100 hands to be placed.'), findsOne);
  });

  testWidgets('when the server can\'t be asked, says so', (tester) async {
    // When
    await _show(tester, _FakeRanked(week: null));

    // Then
    expect(find.text('Couldn\'t load the standings.'), findsOne);
  });

  testWidgets('the standings fit a small phone without overflowing', (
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
        week: [
          for (var i = 0; i < 12; i++)
            RankedStandingRowDto(
              place: i + 1,
              name: 'A long player name $i',
              hands: 400,
              perHand: -12.5,
              isMe: i == 11,
            ),
        ],
      ),
    );

    // Then
    expect(tester.takeException(), isNull);
  });
}
