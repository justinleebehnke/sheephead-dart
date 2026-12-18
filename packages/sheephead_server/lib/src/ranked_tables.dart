import 'ai_scorer.interface.dart';
import 'clock.interface.dart';
import 'create_table_request.dto.dart';
import 'daily_results.dto.dart';
import 'game_table.interface.dart';
import 'leave_watch.interface.dart';
import 'ranked_match.dto.dart';
import 'ranked_tables.interface.dart';
import 'record_store.interface.dart';
import 'seed_source.interface.dart';
import 'table_registry.interface.dart';
import 'package:sheephead_engine/sheephead_engine.dart';

/// Opens a private table for each hand of a player's ranked match in turn,
/// dealt from a fresh seed with the computer in the other seats.
class RankedTables implements IRankedTables {
  RankedTables(
    this._tables,
    this._store,
    this._scorer,
    this._seeds,
    this._leaving,
    this._clock,
  ) {
    // Hands left unfinished before a restart: keep their scores when they
    // end, like any other.
    final players = {
      for (final r in _store.all())
        if (r case {'kind': 'rankedSeat', 'email': final String e}) e,
    };
    for (final player in players) {
      for (final sat in _seats(player)) {
        if (_scoreOf(sat) == null) _watch(sat);
      }
    }
  }

  final ITableRegistry _tables;
  final IRecordStore _store;
  final IAiScorer _scorer;
  final ISeedSource _seeds;
  final ILeaveWatch _leaving;
  final IClock _clock;

  /// Hands in a match: 5 rounds of 4 (Epic K.1).
  static const _length = 20;

  /// Points against the AI lost by leaving a hand for the computer to
  /// finish (Epic K.4).
  static const _leavingPenalty = 3;

  /// The rating is over this many recent hands: 20 matches (Epic K.1).
  static const _window = 400;

  /// Hands before a rating is more than provisional: about enough to tell
  /// a beginner from the AI (Epic K.1).
  static const _settledAt = 100;

  /// Hands finished this week to be placed on the week's standings: one
  /// match.
  static const _fewestThisWeek = 20;

  /// How many lead the standings, shown to everyone.
  static const _top = 10;

  @override
  RankedPlayResult play(String email) {
    final latest = _seats(email).lastOrNull;
    if (latest == null) return _open(email, match: 1, hand: 1);
    if (_scoreOf(latest) == null) {
      if (_tables.find(latest.seat.code) != null) return latest.seat;
    }
    return latest.seat.hand < _length
        ? _open(email, match: latest.match, hand: latest.seat.hand + 1)
        : _open(email, match: latest.match + 1, hand: 1);
  }

  RankedPlayResult _open(
    String email, {
    required int match,
    required int hand,
  }) {
    final mySeat = (hand - 1) % 4;
    final seed = _seeds.next();
    final table = switch (_tables.open(
      CreateTableRequestDto(
        rounds: 1,
        handsPerGame: 1,
        seed: seed,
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
    if (table == null) return const RankedTablesFull();
    final joined = table.join('You');
    if (joined is! Joined) return const RankedTablesFull();
    final seat = RankedSeat(
      code: table.code,
      token: joined.token,
      seat: joined.seat,
      hand: hand,
    );
    _store.add('ranked-${seat.code}', {
      'kind': 'rankedSeat',
      'email': email,
      'match': match,
      'hand': hand,
      'seed': seed,
      'code': seat.code,
      'token': seat.token,
      'seat': seat.seat,
    });
    _watch(_Sat(email, match, seed, seat));
    return seat;
  }

  /// Keeps the score the moment [sat]'s hand ends, so it is never lost
  /// with a table dropped later.
  void _watch(_Sat sat) {
    final table = _tables.find(sat.seat.code);
    if (table == null) return;
    table.finished.then((_) => _scoreOf(sat));
    _leaving.watch(
      table,
      sat.seat.seat,
      () => _store.add('ranked-${sat.seat.code}-left', {
        'kind': 'rankedLeft',
        'code': sat.seat.code,
      }),
    );
  }

  /// [seat]'s score against the AI: as kept, or read from its table once
  /// its hand is over (and then kept).
  RankedHandDto? _scoreOf(_Sat sat) {
    for (final r in _store.all()) {
      if (r case {
        'kind': 'rankedScore',
        'code': final String code,
        'points': final int points,
        'ai': final int ai,
      } when code == sat.seat.code) {
        return _hand(sat, points, ai);
      }
    }
    final points = _tables.find(sat.seat.code)?.finalScore(sat.seat.seat);
    if (points == null) return null;
    final ai = _scorer.aiPoints(sat.seed, sat.seat.seat);
    _store.add('ranked-${sat.seat.code}-score', {
      'kind': 'rankedScore',
      'email': sat.email,
      'code': sat.seat.code,
      'points': points,
      'ai': ai,
      'at': _clock.now().toUtc().toIso8601String(),
    });
    return _hand(sat, points, ai);
  }

  /// [sat]'s hand scored against the AI, less the penalty if they left it.
  RankedHandDto _hand(_Sat sat, int points, int ai) {
    final hasLeft = _store.all().any(
      (r) => r['kind'] == 'rankedLeft' && r['code'] == sat.seat.code,
    );
    return RankedHandDto(
      points: points,
      ai: ai,
      vsAi: points - ai - (hasLeft ? _leavingPenalty : 0),
      hasLeft: hasLeft,
    );
  }

  /// Whether [sat]'s hand was scored at or after [from].
  bool _isScoredSince(_Sat sat, DateTime from) => _store.all().any(
    (r) =>
        r['kind'] == 'rankedScore' &&
        r['code'] == sat.seat.code &&
        r['at'] is String &&
        !DateTime.parse(r['at']! as String).isBefore(from),
  );

  /// Where [email] has sat for ranked hands, in order.
  List<_Sat> _seats(String email) =>
      [
        for (final r in _store.all())
          if (r case {
            'kind': 'rankedSeat',
            'email': final String e,
            'match': final int match,
            'hand': final int hand,
            'seed': final int seed,
            'code': final String code,
            'token': final String token,
            'seat': final int seat,
          } when e == email)
            _Sat(
              email,
              match,
              seed,
              RankedSeat(code: code, token: token, seat: seat, hand: hand),
            ),
      ]..sort((a, b) {
        final byMatch = a.match.compareTo(b.match);
        return byMatch != 0 ? byMatch : a.seat.hand.compareTo(b.seat.hand);
      });

  @override
  RankedMatchDto match(String email) {
    final seats = _seats(email);
    final current = seats.lastOrNull?.match;
    return RankedMatchDto(
      length: _length,
      hands: [
        for (final sat in seats)
          if (sat.match == current) ?_scoreOf(sat),
      ],
    );
  }

  @override
  RankedRatingDto rating(String email) {
    final all = [for (final sat in _seats(email)) ?_scoreOf(sat)];
    final hands = all.length > _window
        ? all.sublist(all.length - _window)
        : all;
    return RankedRatingDto(
      hands: hands.length,
      perHand: _average(hands),
      isProvisional: hands.length < _settledAt,
    );
  }

  @override
  List<RankedStandingRowDto> standings(String email, StandingsPeriod period) {
    final players = {
      for (final r in _store.all())
        if (r case {'kind': 'rankedSeat', 'email': final String e}) e,
    };
    final placed =
        [
          for (final player in players)
            if (_standing(player, period) case final standing?)
              (player, standing),
        ]..sort((a, b) {
          final byAvg = b.$2.perHand.compareTo(a.$2.perHand);
          return byAvg != 0 ? byAvg : a.$1.compareTo(b.$1);
        });
    final me = placed.indexWhere((p) => p.$1 == email);
    return [
      for (final (i, (player, standing)) in placed.indexed)
        if (i < _top || (me >= 0 && (i - me).abs() <= 1))
          RankedStandingRowDto(
            place:
                1 + placed.where((p) => p.$2.perHand > standing.perHand).length,
            email: player,
            hands: standing.hands,
            perHand: standing.perHand,
            isMe: player == email,
          ),
    ];
  }

  /// [email]'s hands and average a hand over [period], or null if they
  /// have too few hands to be placed in it.
  RankedRatingDto? _standing(String email, StandingsPeriod period) {
    switch (period) {
      case StandingsPeriod.allTime:
        final settled = rating(email);
        return settled.isProvisional ? null : settled;
      case StandingsPeriod.week:
        final hands = [
          for (final sat in _seats(email))
            if (_isScoredSince(sat, _monday())) ?_scoreOf(sat),
        ];
        if (hands.length < _fewestThisWeek) return null;
        return RankedRatingDto(
          hands: hands.length,
          perHand: _average(hands),
          isProvisional: false,
        );
    }
  }

  /// Points against the AI a hand; 0 for no hands.
  double _average(List<RankedHandDto> hands) =>
      hands.isEmpty ? 0 : hands.fold(0, (a, h) => a + h.vsAi) / hands.length;

  /// The Monday that began this week (UTC).
  DateTime _monday() {
    final now = _clock.now().toUtc();
    return DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - DateTime.monday));
  }
}

/// A seat a player took for a ranked hand, with its match and seed.
class _Sat {
  const _Sat(this.email, this.match, this.seed, this.seat);
  final String email;
  final int match;
  final int seed;
  final RankedSeat seat;
}
