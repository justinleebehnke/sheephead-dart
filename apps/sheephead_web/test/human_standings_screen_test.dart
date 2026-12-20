import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/daily_match.dto.dart';
import 'package:sheephead_web/src/human_ranked.dto.dart';
import 'package:sheephead_web/src/human_ranked.interface.dart';
import 'package:sheephead_web/src/human_standings_screen.dart';

class _FakeRanked implements IHumanRanked {
  _FakeRanked(this.rows);
  final List<HumanStandingRowDto>? rows;

  @override
  Future<List<HumanStandingRowDto>?> standings(String session) async => rows;

  @override
  Future<String?> current(String session) async => null;
  @override
  Future<DailyTicketDto?> join(String session, String code) async => null;
  @override
  Future<DailyTicketDto?> open(String session, {required int seats}) async =>
      null;
}

Future<void> _show(WidgetTester tester, List<HumanStandingRowDto>? rows) =>
    tester
        .pumpWidget(
          MaterialApp(
            home: HumanStandingsScreen(ranked: _FakeRanked(rows), session: 's'),
          ),
        )
        .then((_) => tester.pump());

void main() {
  testWidgets('each player\'s place, name, rating and matches show', (
    tester,
  ) async {
    // When
    await _show(tester, const [
      HumanStandingRowDto(
        place: 1,
        name: 'Ann',
        rating: 1516.4,
        matches: 6,
        isProvisional: false,
        isMe: true,
      ),
      HumanStandingRowDto(
        place: 2,
        name: 'Ben',
        rating: 1484,
        matches: 1,
        isProvisional: true,
        isMe: false,
      ),
    ]);

    // Then
    expect(find.text('1. Ann · 1516 · 6 matches'), findsOneWidget);
    expect(find.text('2. Ben · 1484 (provisional) · 1 match'), findsOneWidget);
  });

  testWidgets('with nobody placed, says how to be', (tester) async {
    // When
    await _show(tester, const []);

    // Then
    expect(find.textContaining('Finish a match'), findsOneWidget);
  });

  testWidgets('says so when the standings cannot be loaded', (tester) async {
    // When
    await _show(tester, null);

    // Then
    expect(find.textContaining('Couldn\'t load'), findsOneWidget);
  });
}
