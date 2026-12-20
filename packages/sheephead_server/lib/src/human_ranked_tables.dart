import 'away_watch.interface.dart';
import 'create_table_request.dto.dart';
import 'elo_rater.interface.dart';
import 'game_table.interface.dart';
import 'human_ranked_tables.interface.dart';
import 'human_standing_row.dto.dart';
import 'record_store.interface.dart';
import 'seat.dto.dart';
import 'table_registry.interface.dart';

/// Opens human ranked matches and seats their players, remembering who
/// sits where so a player can come back to their seat. Once every seat is
/// taken each player is watched: one gone too long ends the match.
class HumanRankedTables implements IHumanRankedTables {
  HumanRankedTables(
    this._tables,
    this._store,
    this._away,
    this._rater, {
    this.turnSeconds = 90,
  }) {
    // Matches from before a restart: ended ones stay ended, and full ones
    // still being played are watched again.
    final codes = {
      for (final r in _store.all())
        if (r case {'kind': 'humanRankedTable', 'code': final String c}) c,
    };
    for (final code in codes) {
      final table = _tables.find(code);
      if (table == null) continue;
      if (_hasEnded(code)) {
        table.endEarly();
      } else {
        _watchIfFull(table);
      }
    }
  }

  final ITableRegistry _tables;
  final IRecordStore _store;
  final IAwayWatch _away;
  final IEloRater _rater;

  /// Seconds each decision gets; a player who lets them run out ends the
  /// match (Epic K.7c).
  final int turnSeconds;

  /// Where every player's rating starts.
  static const _start = 1500.0;

  /// Matches before a rating is more than provisional.
  static const _settledAt = 5;

  /// How many lead the standings, shown to everyone.
  static const _top = 10;

  /// Hands in a match (Epic K.7).
  static const _length = 80;

  @override
  HumanRankedResult open(String email, String name, {required int seats}) {
    final opened = _tables.open(
      CreateTableRequestDto(
        rounds: 1,
        handsPerGame: _length,
        seatCount: seats,
        isHumanOnly: true,
        isCountingAidAllowed: false,
        isKeptUntilOver: true,
        turnSeconds: turnSeconds,
      ),
    );
    return switch (opened) {
      Opened(:final table) => _seat(email, name, table, isNew: true),
      TooManyTables() => const HumanRankedTablesFull(),
    };
  }

  @override
  HumanRankedResult join(String email, String name, String code) {
    final isMatch = _store.all().any(
      (r) => r['kind'] == 'humanRankedTable' && r['code'] == code,
    );
    final table = isMatch ? _tables.find(code) : null;
    if (table == null) return const NoSuchHumanRanked();
    for (final r in _store.all()) {
      if (r case {
        'kind': 'humanRankedSeat',
        'code': final String c,
        'email': final String e,
        'token': final String token,
        'seat': final int seat,
      } when c == code && e == email) {
        return HumanRankedSeat(code: code, token: token, seat: seat);
      }
    }
    return _seat(email, name, table, isNew: false);
  }

  @override
  String? current(String email) {
    final codes = [
      for (final r in _store.all())
        if (r case {
          'kind': 'humanRankedSeat',
          'email': final String e,
          'code': final String code,
          'seat': final int seat,
        } when e == email)
          (code, seat),
    ];
    for (final (code, seat) in codes.reversed) {
      final table = _tables.find(code);
      if (table != null &&
          table.finalScore(seat) == null &&
          !table.isEndedEarly) {
        return code;
      }
    }
    return null;
  }

  HumanRankedResult _seat(
    String email,
    String name,
    IGameTable table, {
    required bool isNew,
  }) {
    final code = table.code;
    if (isNew) {
      _store.add('human-$code', {'kind': 'humanRankedTable', 'code': code});
    }
    return switch (table.join(name)) {
      Joined(:final seat, :final token) => _kept(email, table, seat, token),
      TableFull() => const HumanRankedFull(),
    };
  }

  HumanRankedSeat _kept(
    String email,
    IGameTable table,
    int seat,
    String token,
  ) {
    final code = table.code;
    _store.add('human-$code-$seat', {
      'kind': 'humanRankedSeat',
      'code': code,
      'email': email,
      'seat': seat,
      'token': token,
    });
    _watchIfFull(table);
    return HumanRankedSeat(code: code, token: token, seat: seat);
  }

  /// Once play can begin, watches every seat: a player gone too long ends
  /// the match where it stands (Epic K.7c).
  void _watchIfFull(IGameTable table) {
    final seats = table.seats;
    if (seats.any((s) => s.kind == SeatKind.open)) return;
    for (var seat = 0; seat < seats.length; seat++) {
      _away.watch(table, seat, () => _left(table, seat));
    }
    table.stalled.listen((seat) => _end(table, seat));
    table.finished.then((_) => _keepResult(table, leaver: null));
  }

  /// [seat] has been away too long: mid-hand that ends the match; between
  /// hands the match just waits for them.
  void _left(IGameTable table, int seat) {
    if (!table.isHandUnderway) return;
    _end(table, seat);
  }

  /// Ends the match where it stands, [seat] placed last: they left it
  /// mid-hand, or let their time run out.
  void _end(IGameTable table, int seat) {
    if (table.isEndedEarly) return;
    _store.add('human-${table.code}-left', {
      'kind': 'humanRankedLeft',
      'code': table.code,
      'seat': seat,
    });
    _keepResult(table, leaver: seat);
    table.endEarly();
  }

  /// Keeps how the match ended, once: each seat's player and points, and
  /// who left, if anyone did.
  void _keepResult(IGameTable table, {required int? leaver}) {
    final code = table.code;
    if (_store.all().any(
      (r) => r['kind'] == 'humanRankedResult' && r['code'] == code,
    )) {
      return;
    }
    final emails = <int, String>{
      for (final r in _store.all())
        if (r case {
          'kind': 'humanRankedSeat',
          'code': final String c,
          'seat': final int seat,
          'email': final String email,
        } when c == code)
          seat: email,
    };
    _store.add('human-$code-result', {
      'kind': 'humanRankedResult',
      'code': code,
      'emails': [for (var s = 0; s < emails.length; s++) emails[s]],
      'points': table.runningTotals,
      'leaver': leaver,
    });
  }

  @override
  List<HumanStandingRowDto> standings(String email) {
    final ratings = <String, double>{};
    final matches = <String, int>{};
    for (final r in _store.all()) {
      if (r case {
        'kind': 'humanRankedResult',
        'emails': final List<Object?> emails,
        'points': final List<Object?> points,
      }) {
        final players = emails.cast<String>();
        final after = _rater.rate([
          for (final p in players) ratings[p] ?? _start,
        ], _places(points.cast<int>(), r['leaver'] as int?));
        for (final (i, p) in players.indexed) {
          ratings[p] = after[i];
          matches[p] = (matches[p] ?? 0) + 1;
        }
      }
    }
    final ranked = ratings.keys.toList()
      ..sort((a, b) => ratings[b]!.compareTo(ratings[a]!));
    final rows = <HumanStandingRowDto>[];
    for (final (i, player) in ranked.indexed) {
      final isTied = i > 0 && ratings[ranked[i - 1]] == ratings[player];
      rows.add(
        HumanStandingRowDto(
          place: isTied ? rows.last.place : i + 1,
          email: player,
          rating: ratings[player]!,
          matches: matches[player]!,
          isProvisional: matches[player]! < _settledAt,
          isMe: player == email,
        ),
      );
    }
    final mine = rows.indexWhere((r) => r.isMe);
    return [
      for (final (i, row) in rows.indexed)
        if (i < _top || (mine >= 0 && (i - mine).abs() <= 1)) row,
    ];
  }

  /// Each seat's place: by points, highest first, ties sharing; a player
  /// who left is last.
  List<int> _places(List<int> points, int? leaver) => [
    for (var s = 0; s < points.length; s++)
      s == leaver
          ? points.length
          : 1 +
                [
                  for (var o = 0; o < points.length; o++)
                    if (o != s && o != leaver && points[o] > points[s]) o,
                ].length,
  ];

  bool _hasEnded(String code) => _store.all().any(
    (r) => r['kind'] == 'humanRankedLeft' && r['code'] == code,
  );
}
