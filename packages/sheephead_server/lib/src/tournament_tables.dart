import 'package:sheephead_engine/sheephead_engine.dart';

import 'clock.interface.dart';
import 'create_table_request.dto.dart';
import 'game_table.interface.dart';
import 'record_store.interface.dart';
import 'table_registry.interface.dart';
import 'tournament.dto.dart';
import 'tournament_ai.interface.dart';
import 'tournament_desk.interface.dart';
import 'tournament_tables.interface.dart';

/// One line of the standings before it has a place.
typedef _Placed = ({String email, String? aiName, int played, int points});

/// Opens a private table for each of a player's tournament hands, dealt
/// from the tournament's seeds, with the computer in the other seats.
class TournamentTables implements ITournamentTables {
  TournamentTables(
    this._tables,
    this._store,
    this._desk,
    this._clock,
    this._ais,
  ) {
    // Hands left unfinished before a restart: keep their scores when they
    // end, like any other.
    final entries = {
      for (final r in _store.all())
        if (r case {
          'kind': 'tournamentSeat',
          'email': final String email,
          'id': final String id,
        })
          (email, id),
    };
    for (final (email, id) in entries) {
      for (final seat in _seats(email, id)) {
        if (_scoreOf(seat) == null) _watch(seat);
      }
    }
  }

  final ITableRegistry _tables;
  final IRecordStore _store;
  final ITournamentDesk _desk;
  final IClock _clock;
  final List<ITournamentAi> _ais;

  /// How many lead the standings, shown to everyone.
  static const _top = 10;

  @override
  TournamentPlayResult play(String email) {
    final tournament = _desk.current();
    if (tournament == null) return const NoTournament();
    final latest = _seats(email, tournament.id).lastOrNull;
    if (latest != null &&
        _scoreOf(latest) == null &&
        _tables.find(latest.code) != null) {
      return latest;
    }
    final next = (latest?.hand ?? 0) + 1;
    if (next > tournament.seeds.length) return const TournamentFinished();
    if (!_isOpen(tournament)) return const TournamentClosed();
    return _open(email, tournament, hand: next);
  }

  /// Before [tournament]'s deadline.
  bool _isOpen(TournamentDto tournament) =>
      _clock.now().toUtc().isBefore(DateTime.parse(tournament.endsAt));

  TournamentPlayResult _open(
    String email,
    TournamentDto tournament, {
    required int hand,
  }) {
    final mySeat = (hand - 1) % 4;
    final table = switch (_tables.open(
      CreateTableRequestDto(
        rounds: 1,
        handsPerGame: 1,
        seed: tournament.seeds[hand - 1],
        aiSeats: {
          for (var s = 0; s < 4; s++)
            if (s != mySeat) s: AiKind.rules,
        },
        allPass: AllPassRule.redeal,
        isRoundOfDoublesCutEnabled: false,
        isCountingAidAllowed: false,
        isLastTrickAutoPlayed: false,
        isAutoLayDown: false,
        isKeptUntilOver: true,
      ),
    )) {
      Opened(:final table) => table,
      TooManyTables() => null,
    };
    if (table == null) return const TournamentTablesFull();
    final joined = table.join('You');
    if (joined is! Joined) return const TournamentTablesFull();
    final seat = TournamentSeat(
      code: table.code,
      token: joined.token,
      seat: joined.seat,
      hand: hand,
    );
    _store.add('tournament-${seat.code}', {
      'kind': 'tournamentSeat',
      'id': tournament.id,
      'email': email,
      'hand': hand,
      'code': seat.code,
      'token': seat.token,
      'seat': seat.seat,
    });
    _watch(seat);
    return seat;
  }

  /// Keeps the score the moment [seat]'s hand ends.
  void _watch(TournamentSeat seat) {
    _tables.find(seat.code)?.finished.then((_) => _scoreOf(seat));
  }

  /// What the player scored at [seat]: as kept, or read from its table once
  /// its hand is over (and then kept).
  int? _scoreOf(TournamentSeat seat) {
    for (final r in _store.all()) {
      if (r case {
        'kind': 'tournamentScore',
        'code': final String code,
        'points': final int points,
      } when code == seat.code) {
        return points;
      }
    }
    final points = _tables.find(seat.code)?.finalScore(seat.seat);
    if (points == null) return null;
    _store.add('tournament-${seat.code}-score', {
      'kind': 'tournamentScore',
      'code': seat.code,
      'points': points,
    });
    return points;
  }

  /// Where [email] has sat in tournament [id], in hand order.
  List<TournamentSeat> _seats(String email, String id) => [
    for (final r in _store.all())
      if (r case {
        'kind': 'tournamentSeat',
        'id': final String i,
        'email': final String e,
        'hand': final int hand,
        'code': final String code,
        'token': final String token,
        'seat': final int seat,
      } when e == email && i == id)
        TournamentSeat(code: code, token: token, seat: seat, hand: hand),
  ]..sort((a, b) => a.hand.compareTo(b.hand));

  @override
  TournamentProgressDto? progress(String email) {
    final tournament = _desk.current();
    if (tournament == null) return null;
    final scores = _scores(email, tournament.id);
    return TournamentProgressDto(
      name: tournament.name,
      endsAt: tournament.endsAt,
      isOpen: _isOpen(tournament),
      length: tournament.seeds.length,
      played: scores.length,
      points: scores.fold(0, (a, b) => a + b),
    );
  }

  /// [email]'s points on each hand they finished in tournament [id].
  List<int> _scores(String email, String id) => [
    for (final seat in _seats(email, id)) ?_scoreOf(seat),
  ];

  @override
  List<TournamentStandingRowDto> standings(String email) {
    final tournament = _desk.current();
    if (tournament == null) return const [];
    final length = tournament.seeds.length;
    final players = {
      for (final r in _store.all())
        if (r case {
          'kind': 'tournamentSeat',
          'email': final String e,
          'id': final String id,
        } when id == tournament.id)
          e,
    };
    final placed = <_Placed>[
      for (final player in players)
        if (_scores(player, tournament.id) case final scores
            when scores.isNotEmpty)
          (
            email: player,
            aiName: null,
            played: scores.length,
            points: scores.fold(0, (a, b) => a + b),
          ),
      for (final ai in _ais)
        (
          email: '',
          aiName: ai.name,
          played: length,
          points: ai.points(tournament),
        ),
    ];
    // Ahead of [b]: finished when [b] is not, or as far and more points.
    bool isAhead(_Placed a, _Placed b) {
      final aDone = a.played >= length;
      final bDone = b.played >= length;
      return aDone != bDone ? aDone : a.points > b.points;
    }

    placed.sort((a, b) {
      if (isAhead(a, b)) return -1;
      if (isAhead(b, a)) return 1;
      return a.email.compareTo(b.email);
    });
    final me = placed.indexWhere((p) => p.email == email);
    return [
      for (final (i, p) in placed.indexed)
        if (i < _top || p.aiName != null || (me >= 0 && (i - me).abs() <= 1))
          TournamentStandingRowDto(
            place: 1 + placed.where((q) => isAhead(q, p)).length,
            email: p.email,
            played: p.played,
            points: p.points,
            isMe: p.email == email,
            aiName: p.aiName,
          ),
    ];
  }
}
