import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/daily_match.dto.dart';
import 'package:sheephead_web/src/tournament.dto.dart';
import 'package:sheephead_web/src/tournament.interface.dart';
import 'package:sheephead_web/src/tournament_screen.dart';

class _FakeTournament implements ITournament {
  _FakeTournament({
    this.played = 6,
    this.points = -4,
    this.isOpen = true,
    this.isNone = false,
    this.rows = const [],
  });

  int played;
  int points;
  final bool isOpen;
  final bool isNone;
  final List<TournamentStandingRowDto> rows;
  var plays = 0;

  @override
  Future<TournamentProgressDto?> progress(String session) async => isNone
      ? null
      : TournamentProgressDto(
          name: 'January tournament',
          endsAt: DateTime(2027, 1, 3, 23, 59).toUtc().toIso8601String(),
          isOpen: isOpen,
          length: 80,
          played: played,
          points: points,
        );

  @override
  Future<DailyTicketDto?> play(String session) async {
    plays++;
    return DailyTicketDto(
      code: 'T$plays',
      token: 'tok',
      seat: played % 4,
      hand: played + 1,
    );
  }

  @override
  Future<List<TournamentStandingRowDto>?> standings(String session) async =>
      rows;
}

Future<void> _show(
  WidgetTester tester,
  _FakeTournament tournament, {
  Future<void> Function(DailyTicketDto ticket)? onPlay,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: TournamentScreen(
        tournament: tournament,
        session: 's1',
        onPlay: onPlay ?? (_) async {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('with no tournament on, says so', (tester) async {
    // When
    await _show(tester, _FakeTournament(isNone: true));

    // Then
    expect(find.text('No tournament right now.'), findsOneWidget);
  });

  testWidgets('shows the tournament, its deadline, the player\'s progress '
      'and their next hand', (tester) async {
    // When
    await _show(tester, _FakeTournament());

    // Then
    expect(find.text('January tournament'), findsOneWidget);
    expect(
      find.text(
        'Closes Sun, Jan 3 at 11:59 PM · 20 rounds, the same deals for '
        'everyone',
      ),
      findsOneWidget,
    );
    expect(find.text('6 of 80 hands · −4 points'), findsOneWidget);
    expect(find.text('Play hand 7 of 80'), findsOneWidget);
  });

  testWidgets('playing sits the player at their next hand, then shows how '
      'it went', (tester) async {
    // Given
    final tournament = _FakeTournament();
    DailyTicketDto? opened;
    await _show(
      tester,
      tournament,
      onPlay: (ticket) async {
        opened = ticket;
        tournament
          ..played = 7
          ..points = 2;
      },
    );

    // When
    await tester.tap(find.text('Play hand 7 of 80'));
    await tester.pumpAndSettle();

    // Then
    expect(opened!.hand, 7);
    expect(find.text('7 of 80 hands · 2 points'), findsOneWidget);
  });

  testWidgets('once every hand is played, there is nothing more to play', (
    tester,
  ) async {
    // When
    await _show(tester, _FakeTournament(played: 80, points: 31));

    // Then
    expect(find.text('You\'ve played every hand.'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('after the deadline, it is over', (tester) async {
    // When
    await _show(tester, _FakeTournament(isOpen: false));

    // Then
    expect(find.text('This tournament is over.'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('the standings show everyone, those still playing with how '
      'far they have got', (tester) async {
    // When
    await _show(
      tester,
      _FakeTournament(
        rows: const [
          TournamentStandingRowDto(
            place: 1,
            name: 'Bo',
            played: 80,
            points: 31,
            isMe: false,
          ),
          TournamentStandingRowDto(
            place: 2,
            name: 'Ann',
            played: 6,
            points: -4,
            isMe: true,
          ),
        ],
      ),
    );

    // Then
    expect(
      [
        for (final t in tester.widgetList<Text>(
          find.byKey(const Key('tournament-row')),
        ))
          t.data,
      ],
      ['1. Bo · 31 points', '2. Ann · −4 points · 6 of 80 hands'],
    );
  });

  testWidgets('the tournament fits a small phone without overflowing', (
    tester,
  ) async {
    // Given
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // When
    await _show(
      tester,
      _FakeTournament(
        rows: [
          for (var i = 0; i < 12; i++)
            TournamentStandingRowDto(
              place: i + 1,
              name: 'A long player name $i',
              played: 79,
              points: -120,
              isMe: i == 11,
            ),
        ],
      ),
    );

    // Then
    expect(tester.takeException(), isNull);
  });
}
