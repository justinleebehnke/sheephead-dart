import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import '../drivers/server_driver.dart';
import 'hand_reviews.dart';
import 'player.dart';
import 'table.dart';

/// The entry point specs use: a running Sheephead server.
class Game {
  Game(Uri baseUri) : driver = ServerDriver(baseUri);

  final ServerDriver driver;
  final IProtocolCodec codec = const ProtocolCodec();

  /// A player sends feedback: what they say, and the state of their game.
  /// Returns the report's id, or null if the server refused it.
  Future<String?> sendFeedback(Map<String, Object?> report) async {
    final response = await driver.post('/feedback', report);
    return response.status == 200 ? response.body['id'] as String? : null;
  }

  /// Every report received, as the maintainer reads them; null if refused.
  Future<List<Map<String, Object?>>?> feedbackReports(String adminToken) async {
    final response = await driver.get('/feedback?token=$adminToken');
    if (response.status != 200) return null;
    return [
      for (final r in response.body['reports']! as List)
        r as Map<String, Object?>,
    ];
  }

  /// The finished hand from deal [number] at table [code], as shown to the
  /// holder of [token]; null if the server refuses.
  Future<HandReviewDto?> reviewHand(
    String code,
    int number, {
    required String token,
  }) => HandReviews(driver).at(code, number, token);

  /// The maintainer uploads a day of the daily match; whether it was taken.
  Future<bool> uploadDay(String adminToken, Map<String, Object?> day) async =>
      (await driver.post('/daily?token=$adminToken', day)).status == 200;

  /// The maintainer creates a tournament; whether it was taken.
  Future<bool> createTournament(
    String adminToken, {
    required String id,
    required String name,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async =>
      (await driver.post('/tournaments?token=$adminToken', {
        'id': id,
        'name': name,
        'startsAt': startsAt.toUtc().toIso8601String(),
        'endsAt': endsAt.toUtc().toIso8601String(),
      })).status ==
      200;

  /// The signed-in player's place in the current tournament; null if
  /// there is none or they are refused.
  Future<TournamentProgress?> myTournament(String session) async {
    final response = await driver.get('/tournament?session=$session');
    if (response.status != 200) return null;
    final b = response.body;
    return TournamentProgress(
      b['name']! as String,
      isOpen: b['isOpen']! as bool,
      length: b['length']! as int,
      played: b['played']! as int,
      points: b['points']! as int,
    );
  }

  /// Starts, or comes back to, the player's next tournament hand. Null if
  /// the server refuses.
  Future<DailyHand?> playTournament(String session) async {
    final response = await driver.post('/tournament/play', {
      'session': session,
    });
    if (response.status != 200) return null;
    final code = response.body['code']! as String;
    final token = response.body['token']! as String;
    final player = Player(
      'me',
      response.body['seat']! as int,
      await driver.connect(code, token),
      codec,
      () => driver.connect(code, token),
      (number) => reviewHand(code, number, token: token),
    );
    await player.sees((_) => true, what: 'any view');
    return DailyHand(code, response.body['hand']! as int, player);
  }

  /// The current tournament's standings; null if refused.
  Future<List<(int, String, int, int, bool)>?> tournamentStandings(
    String session,
  ) async {
    final response = await driver.get('/tournament/standings?session=$session');
    if (response.status != 200) return null;
    return [
      for (final row in response.body['rows']! as List)
        if (row case {
          'place': final int place,
          'name': final String name,
          'played': final int played,
          'points': final int points,
          'isMe': final bool isMe,
        })
          (place, name, played, points, isMe),
    ];
  }

  /// Today's daily match as a player sees it before playing; null if none.
  Future<Map<String, Object?>?> todaysMatch() async {
    final response = await driver.get('/daily');
    return response.status == 200 ? response.body : null;
  }

  /// Every archived game, as the maintainer reads them; null if refused.
  Future<List<Map<String, Object?>>?> archivedGames(String adminToken) async {
    final response = await driver.get('/games?token=$adminToken');
    if (response.status != 200) return null;
    return [
      for (final g in response.body['games']! as List)
        g as Map<String, Object?>,
    ];
  }

  /// Opens a table. [deal] stacks the first hand (a test hook the server
  /// only honours in test mode): the dealer's six cards, then each player's
  /// in seat order, then the blind. Seat 0 deals the first hand.
  Future<Table> createTable({
    String? deal,
    int? seed,
    int rounds = 1,
    Map<int, AiKind> aiSeats = const {},
    GameEndRule? gameEnd,
    AllPassRule? allPass,
    bool? cutDoubles,
    bool? tiedHandDoubles,
    bool? autoLastTrick,
    bool? autoLayDown,
    bool? allowObservers,
    bool? faceUp,
    int? turnSeconds,
    int? seats,
  }) async {
    final response = await driver.post('/tables', {
      'rounds': rounds,
      'deal': ?deal,
      'seed': ?seed,
      'gameEnd': ?gameEnd?.name,
      'allPass': ?allPass?.name,
      'cutDoubles': ?cutDoubles,
      'tiedHandDoubles': ?tiedHandDoubles,
      'autoLastTrick': ?autoLastTrick,
      'autoLayDown': ?autoLayDown,
      'allowObservers': ?allowObservers,
      'faceUp': ?faceUp,
      'turnSeconds': ?turnSeconds,
      'seats': ?seats,
      if (aiSeats.isNotEmpty)
        'aiSeats': {
          for (final entry in aiSeats.entries) '${entry.key}': entry.value.name,
        },
    });
    if (response.status != 201) {
      throw StateError('Could not create a table: ${response.body}');
    }
    return Table(response.body['code']! as String, driver, codec);
  }

  void close() => driver.close();

  /// Asks for a sign-in link for [email]; true if the server took it.
  Future<bool> requestSignIn(String email) async =>
      (await driver.post('/login', {'email': email})).status == 200;

  /// Follows a sign-in link; the session token, or null if refused.
  Future<String?> followSignInLink(String code) async {
    final response = await driver.post('/login/verify', {'code': code});
    return response.status == 200 ? response.body['session'] as String? : null;
  }

  /// Whose session this is: their email, or null if it is no session.
  Future<String?> whoAmI(String session) async {
    final response = await driver.get('/me?session=$session');
    return response.status == 200 ? response.body['email'] as String? : null;
  }

  /// The name the table knows a signed-in player by; null if none yet.
  Future<String?> myName(String session) async {
    final response = await driver.get('/me?session=$session');
    return response.body['name'] as String?;
  }

  /// Chooses the signed-in player's name; false if refused.
  Future<bool> chooseName(String session, String name) async =>
      (await driver.post('/me/name', {
        'session': session,
        'name': name,
      })).status ==
      200;

  /// Today's leaderboard as the signed-in player sees it: null until
  /// they have finished the day.
  Future<List<LeaderboardRow>?> todaysLeaderboard(String session) async {
    final response = await driver.get('/daily/leaderboard?session=$session');
    if (response.status != 200) return null;
    return [
      for (final row in response.body['rows']! as List)
        if (row case {
          'place': final int place,
          'name': final String name,
          'total': final int total,
          'isMe': final bool isMe,
        })
          LeaderboardRow(place, name, total, isMe: isMe),
    ];
  }

  /// The signed-in player's scores in today's match, one per hand they
  /// have finished, in order. Null if the server refuses.
  Future<List<int>?> myDailyScores(String session) async {
    final response = await driver.get('/daily/results?session=$session');
    if (response.status != 200) return null;
    return [
      for (final hand in response.body['hands']! as List)
        (hand as Map)['points']! as int,
    ];
  }

  /// The signed-in player's results today: for each hand they finished,
  /// their points beside the best possible, the AI's and a novice
  /// player's; and, once they have finished the day, their place among
  /// everyone who has. Null if the server refuses.
  Future<DailyResults?> myDailyResults(String session) async {
    final response = await driver.get('/daily/results?session=$session');
    if (response.status != 200) return null;
    final rank = response.body['rank'] as Map?;
    return DailyResults(
      [
        for (final hand in response.body['hands']! as List)
          Map<String, Object?>.from(hand as Map),
      ],
      place: rank?['place'] as int?,
      of: rank?['of'] as int?,
      streak: response.body['streak']! as int,
    );
  }

  /// The standings by average points against the AI: this week's, or all
  /// time. Null if the server refuses.
  Future<List<StandingRow>?> standings(
    String session, {
    required bool thisWeek,
  }) async {
    final period = thisWeek ? 'week' : 'all';
    final response = await driver.get(
      '/daily/standings?session=$session&period=$period',
    );
    if (response.status != 200) return null;
    return [
      for (final row in response.body['rows']! as List)
        if (row case {
          'place': final int place,
          'name': final String name,
          'days': final int days,
          'avgVsAi': final num avg,
          'isMe': final bool isMe,
        })
          StandingRow(place, name, days, avg.toDouble(), isMe: isMe),
    ];
  }

  /// The signed-in player's every finished daily match, newest first,
  /// with their points beside the AI's. Null if the server refuses.
  Future<DailyHistory?> myDailyHistory(String session) async {
    final response = await driver.get('/daily/history?session=$session');
    if (response.status != 200) return null;
    final body = response.body;
    return DailyHistory(
      [
        for (final day in body['days']! as List)
          if (day case {
            'date': final String date,
            'points': final int points,
            'ai': final int ai,
            'vsAi': final int vsAi,
          })
            DailyHistoryDay(date, points: points, ai: ai, vsAi: vsAi),
      ],
      daysPlayed: body['daysPlayed']! as int,
      avgVsAi: (body['avgVsAi']! as num).toDouble(),
      streak: body['streak']! as int,
      bestStreak: body['bestStreak']! as int,
    );
  }

  /// Starts, or comes back to, the signed-in player's ranked match: seated
  /// at the table for their next hand. Null if the server refuses.
  Future<DailyHand?> playRanked(String session) async {
    final response = await driver.post('/ranked/play', {'session': session});
    if (response.status != 200) return null;
    final code = response.body['code']! as String;
    final token = response.body['token']! as String;
    final player = Player(
      'me',
      response.body['seat']! as int,
      await driver.connect(code, token),
      codec,
      () => driver.connect(code, token),
      (number) => reviewHand(code, number, token: token),
    );
    await player.sees((_) => true, what: 'any view');
    return DailyHand(code, response.body['hand']! as int, player);
  }

  /// Opens a human ranked match of [seats] (4 or 5) for the signed-in
  /// player, seated at its table. Null if the server refuses.
  Future<HumanRankedTable?> openHumanRanked(
    String session, {
    int seats = 4,
  }) async {
    final response = await driver.post('/human-ranked/open', {
      'session': session,
      'seats': seats,
    });
    if (response.status != 200) return null;
    final code = response.body['code']! as String;
    return HumanRankedTable(code, await _seated(code, response.body));
  }

  /// The signed-in player joins the human ranked match at [code], seated
  /// there. Null if the server refuses.
  Future<Player?> joinHumanRanked(String session, String code) async {
    final response = await driver.post('/human-ranked/join', {
      'session': session,
      'code': code,
    });
    if (response.status != 200) return null;
    return _seated(code, response.body);
  }

  /// The code of the signed-in player's unfinished human ranked match, or
  /// null for none.
  Future<String?> myCurrentHumanRanked(String session) async {
    final response = await driver.get(
      '/human-ranked/current?session=${Uri.encodeQueryComponent(session)}',
    );
    return response.status == 200 ? response.body['code'] as String? : null;
  }

  /// The human ranked standings: the top ten, and the player with those
  /// either side. Null if refused.
  Future<List<HumanStandingRow>?> humanStandings(String session) async {
    final response = await driver.get(
      '/human-ranked/standings?session=${Uri.encodeQueryComponent(session)}',
    );
    if (response.status != 200) return null;
    return [
      for (final row in response.body['rows']! as List)
        if (row case {
          'place': final int place,
          'name': final String name,
          'rating': final num rating,
          'matches': final int matches,
          'isProvisional': final bool isProvisional,
          'isMe': final bool isMe,
        })
          HumanStandingRow(
            place,
            name,
            rating.toDouble(),
            matches,
            isProvisional: isProvisional,
            isMe: isMe,
          ),
    ];
  }

  /// Someone asks for a seat at [code] by the ordinary table route, with a
  /// name but no sign-in. Whether they were seated.
  Future<bool> takesASeatAnonymously(String code) async =>
      (await driver.post('/tables/$code/seats', {'name': 'Stranger'})).status ==
      201;

  Future<Player> _seated(String code, Map<String, Object?> body) async {
    final token = body['token']! as String;
    final player = Player(
      'me',
      body['seat']! as int,
      await driver.connect(code, token),
      codec,
      () => driver.connect(code, token),
      (number) => reviewHand(code, number, token: token),
    );
    await player.sees((_) => true, what: 'any view');
    return player;
  }

  /// The signed-in player's current ranked match: how many hands it has,
  /// and each they have finished against the AI. Null if refused.
  Future<RankedMatch?> myRankedMatch(String session) async {
    final response = await driver.get('/ranked/match?session=$session');
    if (response.status != 200) return null;
    return RankedMatch(response.body['length']! as int, [
      for (final hand in response.body['hands']! as List)
        if (hand case {
          'points': final int points,
          'ai': final int ai,
          'vsAi': final int vsAi,
          'hasLeft': final bool hasLeft,
        })
          RankedHand(points: points, ai: ai, vsAi: vsAi, hasLeft: hasLeft),
    ], _ratingOf(response.body['rating']));
  }

  RankedRating _ratingOf(Object? json) => switch (json) {
    {
      'hands': final int hands,
      'perHand': final num perHand,
      'isProvisional': final bool isProvisional,
    } =>
      RankedRating(hands, perHand.toDouble(), isProvisional: isProvisional),
    _ => throw StateError('No rating in $json'),
  };

  /// The ranked standings as the signed-in player sees them: this week's
  /// or all time. Null if refused.
  Future<List<RankedStandingRow>?> rankedStandings(
    String session, {
    required bool thisWeek,
  }) async {
    final period = thisWeek ? 'week' : 'all';
    final response = await driver.get(
      '/ranked/standings?session=$session&period=$period',
    );
    if (response.status != 200) return null;
    return [
      for (final row in response.body['rows']! as List)
        if (row case {
          'place': final int place,
          'name': final String name,
          'hands': final int hands,
          'perHand': final num perHand,
          'isMe': final bool isMe,
        })
          RankedStandingRow(place, name, hands, perHand.toDouble(), isMe: isMe),
    ];
  }

  /// Waits (up to a few seconds) for the player's latest ranked hand to be
  /// scored, with nobody at the table to watch it end.
  Future<RankedHand> rankedHandScored(String session) async {
    for (var i = 0; i < 100; i++) {
      final hands = (await myRankedMatch(session))?.hands ?? const [];
      if (hands.isNotEmpty) return hands.last;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    throw StateError('No ranked hand was scored.');
  }

  /// Starts, or comes back to, the signed-in player's daily match: seated
  /// at the table for their next hand. Null if the server refuses.
  Future<DailyHand?> playToday(String session) async {
    final response = await driver.post('/daily/play', {'session': session});
    if (response.status != 200) return null;
    final code = response.body['code']! as String;
    final token = response.body['token']! as String;
    final player = Player(
      'me',
      response.body['seat']! as int,
      await driver.connect(code, token),
      codec,
      () => driver.connect(code, token),
      (number) => reviewHand(code, number, token: token),
    );
    await player.sees((_) => true, what: 'any view');
    return DailyHand(code, response.body['hand']! as int, player);
  }
}

/// One row of today's leaderboard: see [Game.todaysLeaderboard].
class LeaderboardRow {
  LeaderboardRow(this.place, this.name, this.total, {this.isMe = false});
  final int place;
  final String name;
  final int total;
  final bool isMe;

  @override
  String toString() => '$place. $name $total${isMe ? ' (me)' : ''}';
}

/// A player's results in today's match: see [Game.myDailyResults].
class DailyResults {
  DailyResults(this.hands, {this.place, this.of, this.streak = 0});
  final List<Map<String, Object?>> hands;
  final int? place;
  final int? of;

  /// Days in a row the player has finished the whole match.
  final int streak;
}

/// A ranked match: see [Game.myRankedMatch].
class RankedMatch {
  RankedMatch(this.length, this.hands, this.rating);

  /// How many hands the match has.
  final int length;
  final List<RankedHand> hands;
  final RankedRating rating;
}

/// One row of the ranked standings: see [Game.rankedStandings].
class RankedStandingRow {
  RankedStandingRow(
    this.place,
    this.name,
    this.hands,
    this.perHand, {
    required this.isMe,
  });
  final int place;
  final String name;
  final int hands;
  final double perHand;
  final bool isMe;
}

/// A player's place in a tournament: see [Game.myTournament].
class TournamentProgress {
  TournamentProgress(
    this.name, {
    required this.isOpen,
    required this.length,
    required this.played,
    required this.points,
  });
  final String name;
  final bool isOpen;
  final int length;
  final int played;
  final int points;
}

/// A player's rating: points against the AI a hand over recent hands.
class RankedRating {
  RankedRating(this.hands, this.perHand, {required this.isProvisional});
  final int hands;
  final double perHand;
  final bool isProvisional;
}

/// One finished ranked hand: the player's points, the AI's from the same
/// seat with the same cards, and the difference.
class RankedHand {
  RankedHand({
    required this.points,
    required this.ai,
    required this.vsAi,
    required this.hasLeft,
  });
  final int points;
  final int ai;
  final int vsAi;

  /// The player left and the computer finished the hand.
  final bool hasLeft;
}

/// One row of the standings: see [Game.standings].
class StandingRow {
  StandingRow(
    this.place,
    this.name,
    this.days,
    this.avgVsAi, {
    this.isMe = false,
  });
  final int place;
  final String name;
  final int days;
  final double avgVsAi;
  final bool isMe;

  @override
  String toString() =>
      '$place. $name $avgVsAi over $days${isMe ? ' (me)' : ''}';
}

/// A player's finished daily matches: see [Game.myDailyHistory].
class DailyHistory {
  DailyHistory(
    this.days, {
    required this.daysPlayed,
    required this.avgVsAi,
    required this.streak,
    required this.bestStreak,
  });
  final List<DailyHistoryDay> days;
  final int daysPlayed;

  /// The player's points less the AI's, on average over [days].
  final double avgVsAi;
  final int streak;
  final int bestStreak;
}

/// One finished daily match: the player's total, the AI's on the same
/// hands, and the difference.
class DailyHistoryDay {
  DailyHistoryDay(
    this.date, {
    required this.points,
    required this.ai,
    required this.vsAi,
  });
  final String date;
  final int points;
  final int ai;
  final int vsAi;

  @override
  String toString() => '$date $points (AI $ai, $vsAi)';
}

/// One row of the human ranked standings.
class HumanStandingRow {
  HumanStandingRow(
    this.place,
    this.name,
    this.rating,
    this.matches, {
    required this.isProvisional,
    required this.isMe,
  });
  final int place;
  final String name;
  final double rating;
  final int matches;
  final bool isProvisional;
  final bool isMe;

  @override
  String toString() => '$place. $name $rating ($matches)';
}

/// A human ranked match's table, and the player who opened it.
class HumanRankedTable {
  HumanRankedTable(this.code, this.player);
  final String code;
  final Player player;
}

/// One hand of a daily match: its table, which hand of the day it is
/// (from 1), and the player seated at it.
class DailyHand {
  DailyHand(this.code, this.number, this.player);
  final String code;
  final int number;
  final Player player;

  /// The computer plays the player's seat until the hand is over.
  Future<void> letTheComputerPlayItOut() async {
    await player.letsTheComputerPlay();
    await player.sees(
      (v) => v.phase is GameResultPhaseViewDto,
      what: 'the hand finished',
    );
  }
}
