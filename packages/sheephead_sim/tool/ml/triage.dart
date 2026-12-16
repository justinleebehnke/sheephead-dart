// Scratch (untested): print each flagged card-play scenario in a review
// file as a readable situation, for sorting by hand: the seat's role, hand,
// the tricks so far, the current trick, the AI's card with the reasons its
// principles give, the "better" card, the seeded outcomes, and a fresh
// look-ahead value for every legal card, played out by the current AI
// (judge.dart plays out with v6).
//
//   dart run tool/ml/triage.dart REVIEW.json SAMPLES [mistake|all]
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'label.dart' as label;

final _daily = GameConfig.daily();
const _af = AiFactory();

void main(List<String> a) {
  final file = const ScenarioCodec(
    ProtocolCodec(),
  ).decodeFile(jsonDecode(File(a[0]).readAsStringSync()))!;
  final samples = int.parse(a[1]);
  final onlyMistakes = a.length < 3 || a[2] == 'mistake';
  final advisor = _af.createAdvisor(_daily);
  Card current(PlayerViewDto v) =>
      (advisor.advise(v)!.command as PlayCardCommandDto).card;
  final rnd = Random(1);
  for (final s in file.scenarios) {
    if (onlyMistakes && s.lookAhead != LookAheadVerdict.mistake) continue;
    final (view, buried) = _viewAt(s);
    if (view == null) continue;
    final phase = view.phase as TrickPlayPhaseViewDto;
    final q = label.lookahead(view, buried, rnd, samples, current, current);
    final advice = advisor.advise(view)!;
    String who(PlayerId id) => id == view.id
        ? 'ME'
        : view.opponents.firstWhere((o) => o.id == id).seat.name;
    String plays(List<PlayedCardDto> ps) =>
        ps.map((p) => '${who(p.playerId)}:${p.card.label}').join(' ');
    final picker = view.isIPicker
        ? 'ME'
        : [
            for (final o in view.opponents)
              if (o.isPicker || o.isStealer) o.seat.name,
          ].join();
    final role = view.isIPicker || view.isIStealer
        ? 'picker${view.isIGoingAlone ? ' alone' : ''}'
        : view.isIPartner ||
              view.hand.contains(const Card(Suit.diamonds, Rank.jack))
        ? 'partner'
        : 'defender';
    stdout
      ..writeln(
        '=== ${s.seed} seat ${s.seat} decision ${s.decision} '
        '[${s.lookAhead?.name}]',
      )
      ..writeln(
        'role $role; picker $picker'
        '${buried.isEmpty ? '' : '; buried ${buried.map((c) => c.label).join(' ')}'}',
      )
      ..writeln('hand ${view.hand.map((c) => c.label).join(' ')}');
    for (final (i, t) in phase.history.indexed) {
      stdout.writeln(
        '  trick ${i + 1}: ${plays(t.plays)} -> ${who(t.winnerId)} (${t.points})',
      );
    }
    stdout
      ..writeln(
        '  now: ${phase.trick.isEmpty ? '(leading)' : plays(phase.trick)}',
      )
      ..writeln(
        'AI ${(s.aiChoice as PlayCardCommandDto).card.label} '
        '(${s.aiPoints}) vs better '
        '${(s.better as PlayCardCommandDto).card.label} (${s.betterPoints})',
      )
      ..writeln('why: ${advice.reasons.join(' | ')}');
    if (q != null) {
      stdout.writeln(
        'look: ${[for (final (i, c) in phase.legalCards.indexed) '${c.label} ${q[i].toStringAsFixed(2)}'].join('  ')}',
      );
    }
  }
}

/// The seat's view at the scenario's decision, with what it buried.
(PlayerViewDto?, List<Card>) _viewAt(ScenarioDto s) {
  const ef = EngineFactory();
  final session = ef.createSession(_daily, ef.createShuffler(s.seed));
  final watch = _Watch(
    _af.createAi(AiKind.rules, _daily, seed: s.seed + s.seat),
    s.decision,
  );
  final players = [
    for (var i = 0; i < _daily.seatCount; i++)
      _af.createPlayer(
        session,
        PlayerId(i),
        i == s.seat
            ? watch
            : _af.createAi(AiKind.rules, _daily, seed: s.seed + i),
      ),
  ];
  players.forEach(session.addObserver);
  for (final p in players) {
    if (watch.view != null) break;
    p.onChanged();
  }
  return (watch.view, watch.buried);
}

class _Watch implements ISheepheadAi {
  _Watch(this._ai, this._at);
  final ISheepheadAi _ai;
  final int _at;
  var _n = 0;
  PlayerViewDto? view;
  List<Card> buried = const [];

  T _count<T>(T c) {
    _n++;
    return c;
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _count(_ai.decidePick(v));
  @override
  CommandDto declareSteal(PlayerViewDto v) => _count(_ai.declareSteal(v));
  @override
  CommandDto decideBury(PlayerViewDto v) {
    final c = _ai.decideBury(v);
    if (c is BuryCommandDto) buried = c.cards;
    return _count(c);
  }

  @override
  CommandDto decidePlay(PlayerViewDto v) {
    if (_n == _at && view == null) view = v;
    return _count(_ai.decidePlay(v));
  }
}
