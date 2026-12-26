// Scratch: counterfactual mining (BACKLOG R, "oracle mining at scale").
// For every decision the rules AI makes in a stand-alone hand, from every
// seat, replay the hand once for each other option (the AI playing on
// after it) and note the gain beside a description of the situation.
// Every alternative is kept, losses too, so the mean gain of "in situation
// S, do B instead of A" over many deals is an honest estimate, not the
// hindsight of the deals where B happened to win. Equal cards are skipped.
//
// Totals are kept per situation key at three levels of detail and the
// whole table is rewritten to OUT every 200 deals, so a long run can be
// read at any time. mine_report.dart merges and ranks the files.
//
//   mine FIRST_SEED DEALS OUT
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

const _engines = EngineFactory();
const _ais = AiFactory();
final _config = GameConfig.daily();
final _trump = TrumpEvaluator(_config.trumpOrder);
final _values = CardValues(_trump, TrickResolver(_trump));
final _reader = TableReader(_config, _values, PartnerReader(_config, _values));
final _counter = PickCounter(_config, _trump);
final _equal = _ais.createEqualCards(_config);

/// key -> [n, sum, sum of squares]
final _totals = <String, List<double>>{};

void main(List<String> a) {
  final first = int.parse(a[0]), deals = int.parse(a[1]);
  final out = File(a[2]);
  for (var seed = first; seed < first + deals; seed++) {
    for (var seat = 0; seat < 4; seat++) {
      _mine(seed, seat);
    }
    if ((seed - first + 1) % 200 == 0 || seed == first + deals - 1) {
      _dump(out, seed - first + 1);
    }
  }
}

void _mine(int seed, int seat) {
  final ai = _play(seed, seat, const [], null);
  for (final (i, d) in ai.decisions.indexed) {
    final before = [for (final x in ai.decisions.take(i)) x.command];
    for (final option in d.options) {
      if (_same(option, d.command) || _isEqual(option, d.command, d.view)) {
        continue;
      }
      final line = _play(seed, seat, [...before, option], i + 1);
      final gain = (line.points - ai.points).toDouble();
      for (final key in _keys(d.view, d.command, option)) {
        final t = _totals.putIfAbsent(key, () => [0, 0, 0]);
        t[0] += 1;
        t[1] += gain;
        t[2] += gain * gain;
      }
    }
  }
}

void _dump(File out, int deals) {
  final b = StringBuffer('# deals $deals\n');
  _totals.forEach((k, t) => b.writeln('$k\t${t[0]}\t${t[1]}\t${t[2]}'));
  out.writeAsStringSync(b.toString());
}

// --- The situation -------------------------------------------------------

/// Three levels of detail, coarse to fine, so sparse situations still add
/// up to something at the coarser levels.
List<String> _keys(PlayerViewDto v, CommandDto ai, CommandDto alt) {
  final phase = v.phase;
  switch (phase) {
    case PickPhaseViewDto():
      final pos = v.opponents.where((o) => o.isPassed).length;
      final count = v.hand.fold(0, (s, c) => s + _counter.value(c));
      final need = _counter.need(pos, v.hand);
      final margin = (count - need).clamp(-6, 6);
      final move = '${_name(ai)}>${_name(alt)}';
      return [
        '1|pick|pos$pos|$move',
        '2|pick|pos$pos|margin$margin|$move',
        '3|pick|pos$pos|margin$margin|${v.isIDealer ? 'dealer' : '-'}|$move',
      ];
    case BuryPhaseViewDto():
      final move = '${_bury(ai)}>${_bury(alt)}';
      return ['1|bury|$move', '2|bury|$move', '3|bury|$move'];
    case StealPhaseViewDto():
      final move = '${_name(ai)}>${_name(alt)}';
      return ['1|steal|$move', '2|steal|$move', '3|steal|$move'];
    case TrickPlayPhaseViewDto():
      final r = _reader.read(v, phase);
      final role = switch (r.role) {
        PlayRole.picker => r.isGoingAlone ? 'pickerAlone' : 'picker',
        PlayRole.partner => r.isPartnerRevealed ? 'partner' : 'partnerHidden',
        PlayRole.defender => 'defender',
      };
      final pos = r.trick.isEmpty ? 'lead' : 'pos${r.trick.length + 1}';
      final trick = 'trick${phase.history.length + 1}';
      final w = r.winning;
      final ctx = w == null
          ? (r.isPickerLast ? 'pickerLast' : '-')
          : [
              r.friends.contains(w.playerId) ? 'friendWins' : 'enemyWins',
              r.isWinnerSafe ? 'safe' : 'open',
              r.winningCards.isEmpty ? 'cantWin' : 'canWin',
              'pts${(r.trickPoints ~/ 10).clamp(0, 3) * 10}',
            ].join(',');
      final aiCard = (ai as PlayCardCommandDto).card;
      final altCard = (alt as PlayCardCommandDto).card;
      final move = '${_class(aiCard, r)}>${_class(altCard, r)}';
      return [
        '1|play|$role|$pos|$move',
        '2|play|$role|$pos|$ctx|$move',
        '3|play|$role|$pos|$ctx|$trick|$move',
      ];
    default:
      return const [];
  }
}

/// A card's kind, and '+' when it would take the trick as it stands.
String _class(Card c, TableReadDto r) {
  final kind = switch ((_trump.isTrump(c), c.rank, c.suit)) {
    (true, Rank.queen, Suit.clubs) || (true, Rank.seven, _) => 'Top',
    (true, Rank.queen, _) => 'Q',
    (true, Rank.jack, Suit.diamonds) => 'JD',
    (true, Rank.jack, _) => 'J',
    (true, Rank.ace || Rank.ten, _) => 'Dpts',
    (true, _, _) => 'Dlow',
    (false, Rank.ace, _) => 'FA',
    (false, Rank.ten, _) => 'F10',
    (false, Rank.king, _) => 'FK',
    (false, _, _) => 'Flow',
  };
  return r.winningCards.contains(c) ? '$kind+' : kind;
}

String _name(CommandDto c) => switch (c) {
  PickCommandDto() => 'pick',
  PassCommandDto() => 'pass',
  StealCommandDto() => 'steal',
  DeclineStealCommandDto() => 'decline',
  _ => '?',
};

/// A bury by what it gives up: trump buried, points buried, chop.
String _bury(CommandDto c) {
  final b = c as BuryCommandDto;
  final trumps = b.cards.where(_trump.isTrump).length;
  final points = b.cards.fold(0, (s, x) => s + _trump.cardPoints(x));
  return 't$trumps,p${(points ~/ 5) * 5}${b.chop ? ',chop' : ''}';
}

bool _isEqual(CommandDto a, CommandDto b, PlayerViewDto view) =>
    switch ((a, b)) {
      (PlayCardCommandDto(card: final x), PlayCardCommandDto(card: final y)) =>
        _equal.equalTo(y, view).contains(x),
      _ => false,
    };

bool _same(CommandDto a, CommandDto b) => switch ((a, b)) {
  (PickCommandDto(), PickCommandDto()) ||
  (PassCommandDto(), PassCommandDto()) ||
  (StealCommandDto(), StealCommandDto()) ||
  (DeclineStealCommandDto(), DeclineStealCommandDto()) => true,
  (PlayCardCommandDto(card: final x), PlayCardCommandDto(card: final y)) =>
    x == y,
  (
    BuryCommandDto(cards: final x, chop: final xc),
    BuryCommandDto(cards: final y, chop: final yc),
  ) =>
    xc == yc && x.toSet().containsAll(y) && y.toSet().containsAll(x),
  _ => false,
};

// --- Replaying a hand ----------------------------------------------------

typedef _Decision = ({
  PlayerViewDto view,
  CommandDto command,
  List<CommandDto> options,
});

/// The hand from [seed], the rules AI in every seat (seeded seed + seat, as
/// at a daily table); [seat] plays [moves] up to [switchAt], then the AI.
({int points, List<_Decision> decisions}) _play(
  int seed,
  int seat,
  List<CommandDto> moves,
  int? switchAt,
) {
  final session = _engines.createSession(
    _config,
    _engines.createShuffler(seed),
  );
  ISheepheadAi aiFor(int i) =>
      _ais.createAi(AiKind.rules, _config, seed: seed + i);
  final watched = _Watched(aiFor(seat), moves, switchAt);
  final players = [
    for (var i = 0; i < _config.seatCount; i++)
      _ais.createPlayer(session, PlayerId(i), i == seat ? watched : aiFor(i)),
  ];
  players.forEach(session.addObserver);
  for (final p in players) {
    p.onChanged();
  }
  final points = switch (session.viewFor(PlayerId(seat)).phase) {
    GameResultPhaseViewDto(:final standings) =>
      standings.firstWhere((s) => s.id == PlayerId(seat)).runningTotal,
    _ => 0,
  };
  return (points: points, decisions: watched.decisions);
}

class _Watched implements ISheepheadAi {
  _Watched(this._ai, this._moves, this._switchAt);

  final ISheepheadAi _ai;
  final List<CommandDto> _moves;
  final int? _switchAt;
  final decisions = <_Decision>[];

  /// Only the AI's own line records views and options (the miner reads
  /// them from it alone), so a replay skips that work.
  bool get _isAiLine => _moves.isEmpty;

  CommandDto _decide(
    PlayerViewDto view,
    CommandDto Function() ai,
    List<CommandDto> Function() options,
  ) {
    final i = decisions.length;
    final isOwn = i < _moves.length && (_switchAt == null || i < _switchAt);
    final command = isOwn ? _moves[i] : ai();
    decisions.add((
      view: view,
      command: command,
      options: _isAiLine ? options() : const [],
    ));
    return command;
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _decide(
    v,
    () => _ai.decidePick(v),
    () => [PickCommandDto(v.id), PassCommandDto(v.id)],
  );

  @override
  CommandDto decideBury(PlayerViewDto v) =>
      _decide(v, () => _ai.decideBury(v), () => _buries(v));

  @override
  CommandDto declareSteal(PlayerViewDto v) => _decide(
    v,
    () => _ai.declareSteal(v),
    () => [DeclineStealCommandDto(v.id), StealCommandDto(v.id)],
  );

  @override
  CommandDto decidePlay(PlayerViewDto v) => _decide(
    v,
    () => _ai.decidePlay(v),
    () => switch (v.phase) {
      TrickPlayPhaseViewDto(:final legalCards) => [
        for (final c in legalCards) PlayCardCommandDto(playerId: v.id, card: c),
      ],
      _ => const [],
    },
  );

  static List<CommandDto> _buries(PlayerViewDto v) {
    final phase = v.phase;
    if (phase is! BuryPhaseViewDto) return const [];
    final hand = v.hand;
    return [
      for (var a = 0; a < hand.length; a++)
        for (var b = a + 1; b < hand.length; b++)
          for (final chop in [false, true])
            if (phase.announcedBuryCards.contains(hand[a]) ||
                    phase.announcedBuryCards.contains(hand[b])
                ? chop
                : !chop || phase.isChopAllowed)
              BuryCommandDto(
                playerId: v.id,
                cards: [hand[a], hand[b]],
                chop: chop,
              ),
    ];
  }
}
