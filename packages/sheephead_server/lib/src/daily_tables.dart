import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'create_table_request.dto.dart';
import 'daily_desk.interface.dart';
import 'daily_results.dto.dart';
import 'daily_tables.interface.dart';
import 'game_table.interface.dart';
import 'hand_review.interface.dart';
import 'record_store.interface.dart';
import 'table_registry.interface.dart';

/// Opens a private table for each of a player's daily hands in turn,
/// dealt from the hand's seed with the computer in the other seats. Its
/// store remembers where each player sits and, once a hand is over, what
/// they scored, so a player who comes back carries on where they were.
class DailyTables implements IDailyTables {
  DailyTables(this._days, this._tables, this._store, this._review) {
    // Hands left unfinished before a restart: keep their scores when they
    // end, like any other.
    for (final r in _store.all()) {
      if (r case {
        'kind': 'seat',
        'email': final String email,
        'date': final String date,
        'code': final String code,
        'token': final String token,
        'seat': final int seat,
        'hand': final int hand,
      }) {
        _watch(
          email,
          date,
          DailySeat(code: code, token: token, seat: seat, hand: hand),
        );
      }
    }
  }

  final IDailyDesk _days;
  final ITableRegistry _tables;
  final IRecordStore _store;
  final IHandReview _review;

  @override
  DailyPlayResult play(String email) {
    final day = _days.today();
    if (day == null) return const NoMatchToday();
    final seat = _latestSeat(email, day.date);
    if (seat != null && _scoreOf(email, day.date, seat) == null) {
      // Unfinished tables are kept until their hand is over, so it is here
      // unless a server without storage restarted.
      if (_tables.find(seat.code) != null) return seat;
    }
    final number = (seat?.hand ?? 0) + 1;
    if (number > day.hands.length) return const DayDone();
    return _open(email, day.date, number, day.hands[number - 1]);
  }

  @override
  DailyResultsDto results(String email) {
    final day = _days.today();
    if (day == null) return const DailyResultsDto(hands: []);
    final mine = _scores(email, day.date);
    final hands = [
      for (final (i, points) in mine.indexed)
        DailyHandResultDto(
          points: points,
          best: day.hands[i].best,
          ai: day.hands[i].ai,
          novice: day.hands[i].novice,
          seed: day.hands[i].seed,
          seat: day.hands[i].seat,
          moments: _momentsOf(email, day.date, i + 1),
        ),
    ];
    final streak = _streak(email, day.date);
    if (mine.length < day.hands.length) {
      return DailyResultsDto(hands: hands, streak: streak);
    }
    final total = mine.fold(0, (a, b) => a + b);
    final totals = [
      for (final player in _players(day.date))
        if (_scores(player, day.date) case final scores
            when scores.length == day.hands.length)
          scores.fold(0, (a, b) => a + b),
    ];
    return DailyResultsDto(
      hands: hands,
      place: 1 + totals.where((t) => t > total).length,
      of: totals.length,
      streak: streak,
    );
  }

  @override
  DailyHistoryDto history(String email) {
    final days = _finishedDays(email);
    return DailyHistoryDto(
      days: days,
      daysPlayed: days.length,
      avgVsAi: days.isEmpty ? 0 : _average(days),
      streak: switch (_days.today()) {
        final today? => _streak(email, today.date),
        null => 0,
      },
      bestStreak: _longestRun([for (final d in days) d.date]),
    );
  }

  /// The most days in a row among [dates], newest first.
  int _longestRun(List<String> dates) {
    var best = 0;
    var run = 0;
    DateTime? previous;
    for (final date in dates) {
      final day = DateTime.parse('${date}T00:00:00Z');
      final follows = previous != null && previous.difference(day).inDays == 1;
      run = follows ? run + 1 : 1;
      if (run > best) best = run;
      previous = day;
    }
    return best;
  }

  /// Every day [email] finished, newest first, against the AI.
  List<DailyHistoryDayDto> _finishedDays(String email) => [
    for (final date in _datesOf(email).toList()..sort((a, b) => b.compareTo(a)))
      if ((_days.dayFor(date), _scores(email, date)) case (
        final day?,
        final scores,
      ) when scores.length == day.hands.length)
        _dayResult(date, scores, day),
  ];

  DailyHistoryDayDto _dayResult(
    String date,
    List<int> scores,
    DailyDayDto day,
  ) {
    final points = scores.fold(0, (a, b) => a + b);
    final ai = day.hands.fold(0, (a, h) => a + h.ai);
    return DailyHistoryDayDto(
      date: date,
      points: points,
      ai: ai,
      vsAi: points - ai,
    );
  }

  /// Every date [email] has sat down to the match.
  Set<String> _datesOf(String email) => {
    for (final r in _store.all())
      if (r case {
        'kind': 'seat',
        'email': final e,
        'date': final String d,
      } when e == email)
        d,
  };

  @override
  List<StandingRowDto> standings(String email, StandingsPeriod period) {
    final from = switch ((period, _days.today())) {
      (StandingsPeriod.allTime, _) => '',
      (StandingsPeriod.week, final today?) => _mondayOf(today.date),
      (StandingsPeriod.week, null) => null,
    };
    if (from == null) return const [];
    final placed = [
      for (final player in _everyone())
        if (_finishedSince(player, from) case final days
            when days.length >= _fewestDays[period]!)
          (player, days.length, _average(days)),
    ]..sort(_byAverage);
    final me = placed.indexWhere((p) => p.$1 == email);
    return [
      for (final (i, (player, days, avg)) in placed.indexed)
        if (i < _top || (me >= 0 && (i - me).abs() <= 1))
          StandingRowDto(
            place: 1 + placed.where((p) => p.$3 > avg).length,
            email: player,
            days: days,
            avgVsAi: avg,
            isMe: player == email,
          ),
    ];
  }

  /// The fewest days finished in a period to be placed in it.
  static const _fewestDays = {
    StandingsPeriod.week: 3,
    StandingsPeriod.allTime: 5,
  };

  /// The days [email] finished on or after [from] (YYYY-MM-DD).
  List<DailyHistoryDayDto> _finishedSince(String email, String from) => [
    for (final day in _finishedDays(email))
      if (day.date.compareTo(from) >= 0) day,
  ];

  double _average(List<DailyHistoryDayDto> days) =>
      days.fold(0, (a, d) => a + d.vsAi) / days.length;

  /// Best average first; equal averages by email, so the order is fixed.
  int _byAverage((String, int, double) a, (String, int, double) b) {
    final byAvg = b.$3.compareTo(a.$3);
    return byAvg != 0 ? byAvg : a.$1.compareTo(b.$1);
  }

  /// The Monday on or before [date], as YYYY-MM-DD.
  String _mondayOf(String date) {
    final day = DateTime.parse('${date}T00:00:00Z');
    return day
        .subtract(Duration(days: day.weekday - DateTime.monday))
        .toIso8601String()
        .substring(0, 10);
  }

  /// Everyone who has sat down to any day's match.
  Set<String> _everyone() => {
    for (final r in _store.all())
      if (r case {'kind': 'seat', 'email': final String e}) e,
  };

  static const _top = 10;

  @override
  List<LeaderboardRowDto>? leaderboard(String email) {
    final day = _days.today();
    if (day == null) return null;
    final count = day.hands.length;
    if (_scores(email, day.date).length < count) return null;
    final finished =
        [
          for (final player in _players(day.date))
            if (_scores(player, day.date) case final scores
                when scores.length == count)
              (player, scores, scores.fold(0, (a, b) => a + b)),
        ]..sort((a, b) {
          final byTotal = b.$3.compareTo(a.$3);
          return byTotal != 0 ? byTotal : a.$1.compareTo(b.$1);
        });
    final me = finished.indexWhere((f) => f.$1 == email);
    return [
      for (final (i, (player, scores, total)) in finished.indexed)
        if (i < _top || (i - me).abs() <= 1)
          LeaderboardRowDto(
            place: 1 + finished.where((f) => f.$3 > total).length,
            email: player,
            total: total,
            hands: scores,
            isMe: player == email,
          ),
    ];
  }

  /// Days in a row ending [today] (or yesterday, while today is not yet
  /// finished) on which the player finished every hand.
  int _streak(String email, String today) {
    bool isFinished(DateTime date) {
      final key = date.toIso8601String().substring(0, 10);
      final day = _days.dayFor(key);
      return day != null && _scores(email, key).length >= day.hands.length;
    }

    var date = DateTime.parse('${today}T00:00:00Z');
    if (!isFinished(date)) date = date.subtract(const Duration(days: 1));
    var days = 0;
    while (isFinished(date)) {
      days++;
      date = date.subtract(const Duration(days: 1));
    }
    return days;
  }

  /// The costly moments kept with the player's score for hand [number].
  List<Map<String, Object?>> _momentsOf(String email, String date, int n) {
    for (final r in _store.all()) {
      if (r case {
        'kind': 'score',
        'email': final String e,
        'date': final String d,
        'hand': final int hand,
        'moments': final List<Object?> moments,
      } when e == email && d == date && hand == n) {
        return [for (final m in moments) Map<String, Object?>.from(m! as Map)];
      }
    }
    return const [];
  }

  /// The player's score for each hand of [date] they have finished.
  List<int> _scores(String email, String date) => [
    for (final seat in _seats(email, date)) ?_scoreOf(email, date, seat),
  ];

  /// Everyone who has sat down to [date]'s match.
  Set<String> _players(String date) => {
    for (final r in _store.all())
      if (r case {
        'kind': 'seat',
        'email': final String e,
        'date': final d,
      } when d == date)
        e,
  };

  DailyPlayResult _open(
    String email,
    String date,
    int number,
    DailyHandDto hand,
  ) {
    final table = switch (_tables.open(_request(hand))) {
      Opened(:final table) => table,
      TooManyTables() => null,
    };
    if (table == null) return const TablesFull();
    final joined = table.join('You');
    if (joined is! Joined) return const TablesFull();
    final seat = DailySeat(
      code: table.code,
      token: joined.token,
      seat: joined.seat,
      hand: number,
    );
    _store.add('$date-${seat.code}', {
      'kind': 'seat',
      'email': email,
      'date': date,
      'code': seat.code,
      'token': seat.token,
      'seat': seat.seat,
      'hand': seat.hand,
    });
    _watch(email, date, seat);
    return seat;
  }

  /// Keeps the player's score the moment the hand at [seat] ends, so it
  /// is never lost with a table dropped later.
  void _watch(String email, String date, DailySeat seat) {
    final table = _tables.find(seat.code);
    if (table == null || _scoreOf(email, date, seat) != null) return;
    table.finished.then((_) => _scoreOf(email, date, seat));
  }

  /// The player's score for the hand at [seat]: as kept, or read from its
  /// table once its hand is over (and then kept).
  int? _scoreOf(String email, String date, DailySeat seat) {
    for (final r in _store.all()) {
      if (r case {
        'kind': 'score',
        'code': final String code,
        'points': final int points,
      } when code == seat.code) {
        return points;
      }
    }
    final table = _tables.find(seat.code);
    final points = table?.finalScore(seat.seat);
    if (table == null || points == null) return null;
    final moves = table.movesOf(seat.seat);
    final hand = _days.dayFor(date)?.hands[seat.hand - 1];
    _store.add('$date-${seat.code}-score', {
      'kind': 'score',
      'email': email,
      'date': date,
      'code': seat.code,
      'hand': seat.hand,
      'points': points,
      'moves': moves,
      'moments': hand == null ? const [] : _review.costlyMoments(hand, moves),
    });
    return points;
  }

  DailySeat? _latestSeat(String email, String date) =>
      _seats(email, date).lastOrNull;

  /// Where the player has sat today, hand by hand.
  List<DailySeat> _seats(String email, String date) {
    final seats = [
      for (final r in _store.all())
        if (r case {
          'kind': 'seat',
          'email': final String e,
          'date': final String d,
          'code': final String code,
          'token': final String token,
          'seat': final int seat,
          'hand': final int hand,
        } when e == email && d == date)
          DailySeat(code: code, token: token, seat: seat, hand: hand),
    ];
    seats.sort((a, b) => a.hand.compareTo(b.hand));
    return seats;
  }

  /// The daily rules: one hand from the day's seed, the computer choosing
  /// every card in the other seats (as when the day was chosen), no
  /// doubles from the cut, a passed-out hand redealt, no helps or timer,
  /// and the table kept for its player until the hand is over.
  CreateTableRequestDto _request(DailyHandDto hand) => CreateTableRequestDto(
    rounds: 1,
    handsPerGame: 1,
    seed: hand.seed,
    aiSeats: {
      for (var seat = 0; seat < 4; seat++)
        if (seat != hand.seat) seat: AiKind.rules,
    },
    allPass: AllPassRule.redeal,
    isRoundOfDoublesCutEnabled: false,
    isCountingAidAllowed: false,
    isLastTrickAutoPlayed: false,
    isAutoLayDown: false,
    isKeptUntilOver: true,
  );
}
