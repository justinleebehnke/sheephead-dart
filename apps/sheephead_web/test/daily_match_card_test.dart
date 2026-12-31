import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/account_keeper.interface.dart';
import 'package:sheephead_web/src/sign_in_outcome.dart';
import 'package:sheephead_web/src/daily_match.dto.dart';
import 'package:sheephead_web/src/daily_match.interface.dart';
import 'package:sheephead_web/src/costly_moment_tile.dart';
import 'package:sheephead_web/src/daily_match_card.dart';
import 'package:sheephead_web/src/clipboard.interface.dart';
import 'package:sheephead_web/src/result_bar.dart';
import 'package:sheephead_web/src/share_text.interface.dart';

DailyHandResultDto _hand(int points) => DailyHandResultDto(
  points: points,
  best: 10,
  ai: 1,
  novice: -2.5,
  seed: 100,
  seat: 2,
  moments: points < 0
      ? const [
          DailyMomentDto(
            played: PickCommandDto(PlayerId(0)),
            aiChoice: PassCommandDto(PlayerId(0)),
            points: -6,
            inHindsight: 1,
            summary: 'Pass',
            reasons: ['Too weak.'],
          ),
          DailyMomentDto(
            played: PlayCardCommandDto(
              playerId: PlayerId(0),
              card: Card(Suit.clubs, Rank.ace),
            ),
            aiChoice: PlayCardCommandDto(
              playerId: PlayerId(0),
              card: Card(Suit.clubs, Rank.ten),
            ),
            points: -6,
            inHindsight: -2,
            summary: 'Play',
            reasons: [],
          ),
        ]
      : const [],
);

class _FakeDaily implements IDailyMatch {
  DailyMatchDto? match = const DailyMatchDto(date: '2026-12-04', hands: 4);
  List<int> played = [];
  int? place;
  int? of;
  int streak = 0;

  @override
  Future<DailyMatchDto?> today() async => match;

  @override
  Future<DailyTicketDto?> play(String session) async => DailyTicketDto(
    code: 'T${played.length + 1}',
    token: 'tok',
    seat: 0,
    hand: played.length + 1,
  );

  List<LeaderboardRowDto>? board;
  @override
  Future<List<LeaderboardRowDto>?> leaderboard(String session) async => board;

  @override
  Future<DailyHistoryDto?> history(String session) async => null;

  @override
  Future<List<StandingRowDto>?> standings(
    String session, {
    required bool allTime,
  }) async => null;

  @override
  Future<DailyResultsDto?> results(String session) async => DailyResultsDto(
    hands: [for (final points in played) _hand(points)],
    place: place,
    of: of,
    streak: streak,
  );
}

class _FakeShare implements IShareText {
  @override
  String forDay(DailyMatchDto match, DailyResultsDto results) =>
      'shared ${match.date} ${results.hands.length}';
  @override
  String squares(List<int> points, List<DailyHandResultDto> day) =>
      'sq${points.join(',')}';
}

class _FakeClipboard implements IClipboard {
  String? copied;
  @override
  Future<void> copy(String text) async => copied = text;
}

class _FakeKeeper implements IAccountKeeper {
  @override
  final ValueNotifier<String?> name = ValueNotifier(null);
  @override
  Future<bool> chooseName(String name) async {
    this.name.value = name;
    return true;
  }

  _FakeKeeper(String? email) : email = ValueNotifier(email);
  @override
  final ValueNotifier<String?> email;
  @override
  String? get session => email.value == null ? null : 's1';
  @override
  Future<bool> requestLink(String email) async => true;
  @override
  Future<SignInOutcome> follow(String link) async => SignInOutcome.refused;
  @override
  void signOut() {}
}

Future<void> _card(
  WidgetTester tester,
  IDailyMatch daily,
  IAccountKeeper keeper, {
  Future<void> Function(DailyTicketDto ticket)? onPlay,
  Future<void> Function(DailyHandResultDto hand)? onPractise,
  Future<void> Function()? onReview,
  Future<void> Function()? onRevisit,
  Future<void> Function()? onHistory,
  IClipboard? clipboard,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        // As on the home screen, the card sits in a scrolling list.
        body: ListView(
          children: [
            DailyMatchCard(
              daily: daily,
              account: keeper,
              onPlay: onPlay ?? (_) async {},
              onPractise: onPractise ?? (_) async {},
              onReview: onReview ?? () async {},
              onRevisit: onRevisit ?? () async {},
              onHistory: onHistory ?? () async {},
              share: _FakeShare(),
              clipboard: clipboard ?? _FakeClipboard(),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('with no match today, the card shows nothing', (tester) async {
    // When
    await _card(tester, _FakeDaily()..match = null, _FakeKeeper('a@b.co'));

    // Then
    expect(find.textContaining('Today\'s match'), findsNothing);
  });

  testWidgets('signed out, a player is asked to sign in to play', (
    tester,
  ) async {
    // When
    await _card(tester, _FakeDaily(), _FakeKeeper(null));

    // Then
    expect(find.text('Sign in to play today\'s match.'), findsOneWidget);
  });

  testWidgets('a signed-in player is offered their next hand', (tester) async {
    // When
    await _card(tester, _FakeDaily()..played = [2], _FakeKeeper('a@b.co'));

    // Then
    expect(find.text('Play hand 2 of 4'), findsOneWidget);
  });

  testWidgets('playing takes the player to the table for that hand, and '
      'afterwards the card moves on', (tester) async {
    // Given
    final daily = _FakeDaily();
    final played = <int>[];
    await _card(
      tester,
      daily,
      _FakeKeeper('a@b.co'),
      onPlay: (ticket) async {
        played.add(ticket.hand);
        daily.played = [...daily.played, 3];
      },
    );

    // When
    await tester.tap(find.text('Play hand 1 of 4'));
    await tester.pumpAndSettle();

    // Then
    expect(played, [1]);
    expect(find.text('Play hand 2 of 4'), findsOneWidget);
  });

  testWidgets('each finished hand shows where it landed', (tester) async {
    // When
    await _card(tester, _FakeDaily()..played = [2, -6], _FakeKeeper('a@b.co'));

    // Then
    expect(find.byType(ResultBar), findsNWidgets(2));
    expect(find.text('Hand 1 · You beat the AI by 1!'), findsOneWidget);
    expect(find.text('You +2'), findsOneWidget);
    expect(find.text('Play hand 3 of 4'), findsOneWidget);
  });

  testWidgets('each hand says plainly how it went beside the AI', (
    tester,
  ) async {
    // When
    await _card(
      tester,
      _FakeDaily()..played = [4, 1, -2],
      _FakeKeeper('a@b.co'),
    );

    // Then
    expect(find.text('Hand 1 · You beat the AI by 3!'), findsOneWidget);
    expect(find.text('Hand 2 · You matched the AI'), findsOneWidget);
    expect(find.text('Hand 3 · 3 behind the AI'), findsOneWidget);
  });

  testWidgets('the card invites play rather than testing', (tester) async {
    // When
    await _card(tester, _FakeDaily(), _FakeKeeper('a@b.co'));

    // Then
    expect(find.textContaining('one try'), findsNothing);
    expect(find.textContaining('whenever you like'), findsOneWidget);
  });

  testWidgets('the place is kept out of sight until the player asks', (
    tester,
  ) async {
    // Given
    await _card(
      tester,
      _FakeDaily()
        ..played = [2, -6, -3, -2]
        ..place = 12
        ..of = 80,
      _FakeKeeper('a@b.co'),
    );
    expect(find.textContaining('12th'), findsNothing);

    // When
    await tester.ensureVisible(find.text('See how others did'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See how others did'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('12th of 80 today'), findsOneWidget);
  });

  testWidgets('asking how others did shows the leaderboard: place, name, '
      'total and squares, with the player\'s own row marked', (tester) async {
    // Given
    await _card(
      tester,
      _FakeDaily()
        ..played = [2, -6, -3, -2]
        ..place = 2
        ..of = 2
        ..board = const [
          LeaderboardRowDto(
            place: 1,
            name: 'Grandma Ann',
            total: 9,
            hands: [3, 2, 2, 2],
            isMe: false,
          ),
          LeaderboardRowDto(
            place: 2,
            name: 'Justin B.',
            total: -9,
            hands: [2, -6, -3, -2],
            isMe: true,
          ),
        ],
      _FakeKeeper('a@b.co'),
    );

    // When
    await tester.ensureVisible(find.text('See how others did'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See how others did'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Grandma Ann'), findsOneWidget);
    expect(find.text('+9'), findsOneWidget);
    expect(find.text('sq3,2,2,2'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('board-me')),
        matching: find.text('Justin B.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('once every hand is played, the card shows the day\'s total', (
    tester,
  ) async {
    // When
    await _card(
      tester,
      _FakeDaily()
        ..played = [2, -6, -3, -2]
        ..place = 12
        ..of = 80,
      _FakeKeeper('a@b.co'),
    );

    // Then
    expect(find.byType(ResultBar), findsNWidgets(5));
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('You −9'), findsOneWidget);
    expect(find.text('AI +4'), findsOneWidget);
    expect(find.text('Novice −10'), findsOneWidget);
    expect(find.textContaining('Play hand'), findsNothing);
  });

  testWidgets('places read as English: 1st, 2nd, 3rd, 11th, 22nd', (
    tester,
  ) async {
    // When
    final texts = <String>[];
    for (final place in const [1, 2, 3, 11, 22]) {
      await tester.pumpWidget(const SizedBox());
      await _card(
        tester,
        _FakeDaily()
          ..played = [0, 0, 0, 0]
          ..place = place
          ..of = 30,
        _FakeKeeper('a@b.co'),
      );
      await tester.ensureVisible(find.text('See how others did'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See how others did'));
      await tester.pumpAndSettle();
      texts.add(
        tester
            .widget<Text>(find.textContaining(' of 30 today'))
            .data!
            .split(' ')[0],
      );
    }

    // Then
    expect(texts, ['1st', '2nd', '3rd', '11th', '22nd']);
  });

  testWidgets('signing in brings up the next hand', (tester) async {
    // Given
    final keeper = _FakeKeeper(null);
    await _card(tester, _FakeDaily(), keeper);

    // When
    keeper.email.value = 'a@b.co';
    await tester.pumpAndSettle();

    // Then
    expect(find.text('Play hand 1 of 4'), findsOneWidget);
  });

  testWidgets('a finished day fits the narrowest phone without overflowing', (
    tester,
  ) async {
    // Given
    tester.view.physicalSize = const Size(320, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // When
    await _card(
      tester,
      _FakeDaily()
        ..played = [-12, 18, -66, 9]
        ..place = 123
        ..of = 4567,
      _FakeKeeper('a@b.co'),
    );

    // Then
    expect(tester.takeException(), isNull);
  });

  testWidgets('a hand shows one thing to try, the costliest, under its bar', (
    tester,
  ) async {
    // When
    await _card(tester, _FakeDaily()..played = [2, -6], _FakeKeeper('a@b.co'));

    // Then
    expect(find.byType(CostlyMomentTile), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(CostlyMomentTile)).dy,
      greaterThan(tester.getTopLeft(find.textContaining('Hand 2')).dy),
    );
  });

  testWidgets('a finished day can be shared: its text is copied, and the '
      'player told', (tester) async {
    // Given
    final clipboard = _FakeClipboard();
    await _card(
      tester,
      _FakeDaily()..played = [1, 2, 3, 4],
      _FakeKeeper('a@b.co'),
      clipboard: clipboard,
    );

    // When
    await tester.ensureVisible(find.text('Share'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pump();

    // Then
    expect(clipboard.copied, 'shared 2026-12-04 4');
    expect(find.textContaining('Copied'), findsOneWidget);
  });

  testWidgets('once the day is finished, the player is asked to help train '
      'the AI by reviewing hands', (tester) async {
    // Given
    var reviews = 0;
    await _card(
      tester,
      _FakeDaily()..played = [1, 2, 3, 4],
      _FakeKeeper('a@b.co'),
      onReview: () async => reviews++,
    );

    // When
    await tester.ensureVisible(find.byKey(const Key('review-ai')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-ai')));
    await tester.pump();

    // Then
    expect(find.textContaining('Help train our AI'), findsOneWidget);
    expect(reviews, 1);
  });

  testWidgets('once the day is finished, the player may go back to hands '
      'they reviewed, to think again', (tester) async {
    // Given
    var revisits = 0;
    await _card(
      tester,
      _FakeDaily()..played = [1, 2, 3, 4],
      _FakeKeeper('a@b.co'),
      onRevisit: () async => revisits++,
    );

    // When
    await tester.ensureVisible(find.byKey(const Key('review-revisit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-revisit')));
    await tester.pump();

    // Then
    expect(revisits, 1);
  });

  testWidgets('before the day is finished, no review is offered', (
    tester,
  ) async {
    // When
    await _card(tester, _FakeDaily()..played = [1], _FakeKeeper('a@b.co'));

    // Then
    expect(find.byKey(const Key('review-ai')), findsNothing);
  });

  testWidgets('a day not yet finished has nothing to share', (tester) async {
    // When
    await _card(tester, _FakeDaily()..played = [1], _FakeKeeper('a@b.co'));

    // Then
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('a finished hand can be practised again with helps on, '
      'straight away', (tester) async {
    // Given
    final practised = <(int, int)>[];
    await _card(
      tester,
      _FakeDaily()..played = [2],
      _FakeKeeper('a@b.co'),
      onPractise: (hand) async => practised.add((hand.seed, hand.seat)),
    );

    // When
    await tester.tap(find.text('Practise with helps'));
    await tester.pumpAndSettle();

    // Then
    expect(practised, [(100, 2)]);
  });

  testWidgets('a streak is shown once there is one', (tester) async {
    // When
    await _card(
      tester,
      _FakeDaily()
        ..played = [1]
        ..streak = 3,
      _FakeKeeper('a@b.co'),
    );

    // Then
    expect(find.text('🔥 3-day streak'), findsOneWidget);
  });

  testWidgets('with no streak, none is shown', (tester) async {
    // When
    await _card(tester, _FakeDaily()..played = [1], _FakeKeeper('a@b.co'));

    // Then
    expect(find.textContaining('streak'), findsNothing);
  });

  testWidgets('a signed-in player may open their results over the days', (
    tester,
  ) async {
    // Given
    var opened = 0;
    await _card(
      tester,
      _FakeDaily()..played = [2],
      _FakeKeeper('a@b.co'),
      onHistory: () async => opened++,
    );

    // When
    await tester.tap(find.byKey(const Key('daily-history')));
    await tester.pump();

    // Then
    expect(opened, 1);
  });

  testWidgets('signed out, there are no results to open', (tester) async {
    // When
    await _card(tester, _FakeDaily(), _FakeKeeper(null));

    // Then
    expect(find.byKey(const Key('daily-history')), findsNothing);
  });
}
