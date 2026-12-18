import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/daily_history_screen.dart';
import 'package:sheephead_web/src/daily_match.dto.dart';
import 'package:sheephead_web/src/daily_match.interface.dart';

class _FakeDaily implements IDailyMatch {
  _FakeDaily(this.answer, {this.rows = const []});
  final DailyHistoryDto? answer;
  final List<StandingRowDto>? rows;
  String? askedWith;
  bool? askedAllTime;

  @override
  Future<List<StandingRowDto>?> standings(
    String session, {
    required bool allTime,
  }) async {
    askedAllTime = allTime;
    return rows;
  }

  @override
  Future<DailyHistoryDto?> history(String session) async {
    askedWith = session;
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DailyHistoryDayDto _day(String date, int points, int ai) =>
    DailyHistoryDayDto(date: date, points: points, ai: ai, vsAi: points - ai);

DailyHistoryDto _history(List<DailyHistoryDayDto> days, {double avg = 0}) =>
    DailyHistoryDto(
      days: days,
      daysPlayed: days.length,
      avgVsAi: avg,
      streak: 2,
      bestStreak: 5,
    );

Future<void> _show(WidgetTester tester, _FakeDaily daily) async {
  await tester.pumpWidget(
    MaterialApp(
      home: DailyHistoryScreen(daily: daily, session: 's1'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('leads with the average against the AI, signed', (tester) async {
    // Given
    final daily = _FakeDaily(_history([_day('2026-12-05', 7, 4)], avg: 1.25));

    // When
    await _show(tester, daily);

    // Then
    expect(find.text('+1.3 vs the AI'), findsOneWidget);
    expect(daily.askedWith, 's1');
  });

  testWidgets('a player behind the AI sees a minus', (tester) async {
    // Given
    final daily = _FakeDaily(_history([_day('2026-12-05', 1, 4)], avg: -3));

    // When
    await _show(tester, daily);

    // Then
    expect(find.text('−3.0 vs the AI'), findsOneWidget);
  });

  testWidgets('tells days played, the streak and the best streak', (
    tester,
  ) async {
    // Given
    final daily = _FakeDaily(_history([_day('2026-12-05', 7, 4)]));

    // When
    await _show(tester, daily);

    // Then
    expect(find.text('1 day played'), findsOneWidget);
    expect(find.text('🔥 2-day streak · best 5'), findsOneWidget);
  });

  testWidgets('lists each day, newest first, with its points beside the '
      'AI\'s', (tester) async {
    // Given
    final daily = _FakeDaily(
      _history([_day('2026-12-05', 7, 4), _day('2026-12-04', -2, 3)]),
    );

    // When
    await _show(tester, daily);

    // Then
    final rows = tester.widgetList<Text>(
      find.descendant(
        of: find.byKey(const Key('history-days')),
        matching: find.byKey(const Key('history-day')),
      ),
    );
    expect(
      [for (final r in rows) r.data],
      ['Sat, Dec 5 · 7 (AI 4) · +3', 'Fri, Dec 4 · −2 (AI 3) · −5'],
    );
  });

  testWidgets('draws a bar for each day, oldest on the left', (tester) async {
    // Given
    final daily = _FakeDaily(
      _history([_day('2026-12-05', 7, 4), _day('2026-12-04', -2, 3)]),
    );

    // When
    await _show(tester, daily);

    // Then
    final bars = find.byKey(const Key('history-bar'));
    expect(bars, findsNWidgets(2));
    expect(
      tester.getCenter(bars.first).dx,
      lessThan(tester.getCenter(bars.last).dx),
    );
    expect(
      tester.widget<Tooltip>(find.byType(Tooltip).first).message,
      'Fri, Dec 4: −5',
    );
  });

  testWidgets('with no finished day, says how to start', (tester) async {
    // Given
    final daily = _FakeDaily(_history(const []));

    // When
    await _show(tester, daily);

    // Then
    expect(
      find.text('Finish a daily match to start your history.'),
      findsOneWidget,
    );
  });

  testWidgets('when the server can\'t be asked, says so', (tester) async {
    // Given
    final daily = _FakeDaily(null);

    // When
    await _show(tester, daily);

    // Then
    expect(find.text('Couldn\'t load your history.'), findsOneWidget);
  });

  testWidgets('a month of days fits a small phone without overflowing', (
    tester,
  ) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final daily = _FakeDaily(
      _history([
        for (var d = 30; d >= 1; d--)
          _day('2026-12-${'$d'.padLeft(2, '0')}', d - 15, 0),
      ], avg: 0.5),
    );

    // When
    await _show(tester, daily);

    // Then
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('history-bar')), findsNWidgets(30));
  });

  testWidgets('a day level with the AI reads ±0', (tester) async {
    // Given
    final daily = _FakeDaily(_history([_day('2026-12-05', 4, 4)]));

    // When
    await _show(tester, daily);

    // Then
    expect(
      tester.widget<Text>(find.byKey(const Key('history-day'))).data,
      'Sat, Dec 5 · 4 (AI 4) · ±0',
    );
  });

  group('standings', () {
    const rows = [
      StandingRowDto(place: 1, name: 'Bo', days: 3, avgVsAi: 2.5, isMe: false),
      StandingRowDto(place: 2, name: 'Ann', days: 4, avgVsAi: -1, isMe: true),
    ];

    Future<void> open(WidgetTester tester, _FakeDaily daily, String tab) async {
      await _show(tester, daily);
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }

    List<String?> lines(WidgetTester tester) => [
      for (final t in tester.widgetList<Text>(
        find.byKey(const Key('standing-row')),
      ))
        t.data,
    ];

    testWidgets('this week lists everyone placed, by name, best first', (
      tester,
    ) async {
      // Given
      final daily = _FakeDaily(_history(const []), rows: rows);

      // When
      await open(tester, daily, 'This week');

      // Then
      expect(lines(tester), [
        '1. Bo · +2.5 · 3 days',
        '2. Ann · −1.0 · 4 days',
      ]);
      expect(daily.askedAllTime, isFalse);
    });

    testWidgets('the player\'s own row stands out', (tester) async {
      // Given
      final daily = _FakeDaily(_history(const []), rows: rows);

      // When
      await open(tester, daily, 'This week');

      // Then
      final mine = tester.widget<Text>(find.text('2. Ann · −1.0 · 4 days'));
      expect(mine.style?.fontWeight, FontWeight.bold);
    });

    testWidgets('all time asks for all time', (tester) async {
      // Given
      final daily = _FakeDaily(_history(const []), rows: rows);

      // When
      await open(tester, daily, 'All time');

      // Then
      expect(daily.askedAllTime, isTrue);
    });

    testWidgets('with no one placed, says how to be', (tester) async {
      // Given
      final daily = _FakeDaily(_history(const []));

      // When
      await open(tester, daily, 'This week');

      // Then
      expect(
        find.text('Finish 3 days this week to be placed.'),
        findsOneWidget,
      );
    });

    testWidgets('all time needs five days', (tester) async {
      // Given
      final daily = _FakeDaily(_history(const []));

      // When
      await open(tester, daily, 'All time');

      // Then
      expect(find.text('Finish 5 days to be placed.'), findsOneWidget);
    });

    testWidgets('when the server can\'t be asked, says so', (tester) async {
      // Given
      final daily = _FakeDaily(_history(const []), rows: null);

      // When
      await open(tester, daily, 'This week');

      // Then
      expect(find.text('Couldn\'t load the standings.'), findsOneWidget);
    });

    testWidgets('back on Me, the player\'s own days show again', (
      tester,
    ) async {
      // Given
      final daily = _FakeDaily(
        _history([_day('2026-12-05', 7, 4)]),
        rows: rows,
      );
      await open(tester, daily, 'This week');

      // When
      await tester.tap(find.text('Me'));
      await tester.pumpAndSettle();

      // Then
      expect(find.byKey(const Key('history-day')), findsOneWidget);
    });
  });
}
