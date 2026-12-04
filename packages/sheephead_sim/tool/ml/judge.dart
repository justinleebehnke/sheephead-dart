// Scratch (untested): a fair second opinion on card-play scenarios. For each
// scenario in a scenario file whose decision is a card, replay the hand to
// that decision and value every legal card by Monte Carlo look-ahead: deals
// sampled from what the seat has seen, played out by v6 card play. Prints
// whether look-ahead prefers the AI's card or the better one, to stderr.
// Writes to stdout the scenario file for players to review: every scenario
// look-ahead calls a mistake, and one control it calls luck or close for
// every two of those, mixed in, each with its verdict.
//
//   dart run tool/ml/judge.dart SCENARIOS.json SAMPLES > review.json
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'label.dart' as label;
import 'players.dart';

final _daily = GameConfig.daily();

void main(List<String> a) {
  final file = const ScenarioCodec(
    ProtocolCodec(),
  ).decodeFile(jsonDecode(File(a[0]).readAsStringSync()))!;
  final samples = int.parse(a[1]);
  final rnd = Random(1);
  final own = policy('v6', 1), other = policy('v6', 2);
  var agreeAi = 0, agreeBetter = 0, neither = 0, n = 0;
  final mistakes = <ScenarioDto>[], controls = <ScenarioDto>[];
  void print(Object line) => stderr.writeln(line);
  print('seed dec   ai  better  look:ai  look:better  look:top  verdict');
  for (final s in file.scenarios) {
    if (s.aiChoice is! PlayCardCommandDto) continue;
    final (view, buried) = _viewAt(s);
    if (view == null) continue;
    final legal = (view.phase as TrickPlayPhaseViewDto).legalCards;
    final q = label.lookahead(view, buried, rnd, samples, own, other);
    if (q == null) continue;
    final aiCard = (s.aiChoice as PlayCardCommandDto).card;
    final betterCard = (s.better as PlayCardCommandDto).card;
    final qa = q[legal.indexOf(aiCard)], qb = q[legal.indexOf(betterCard)];
    var top = 0;
    for (var i = 1; i < q.length; i++) {
      if (q[i] > q[top]) top = i;
    }
    final verdict = legal[top] == betterCard
        ? 'MISTAKE'
        : legal[top] == aiCard
        ? 'luck'
        : 'other';
    final gap = qb - qa;
    final judged = ScenarioDto(
      seed: s.seed,
      seat: s.seat,
      decision: s.decision,
      aiChoice: s.aiChoice,
      better: s.better,
      aiPoints: s.aiPoints,
      betterPoints: s.betterPoints,
      lookAhead: gap > 1
          ? LookAheadVerdict.mistake
          : gap < -1
          ? LookAheadVerdict.luck
          : LookAheadVerdict.close,
    );
    (gap > 1 ? mistakes : controls).add(judged);
    if (verdict == 'MISTAKE') agreeBetter++;
    if (verdict == 'luck') agreeAi++;
    if (verdict == 'other') neither++;
    n++;
    print(
      '${s.seed} ${s.decision} ${aiCard.label} ${betterCard.label} '
      '${qa.toStringAsFixed(2)} ${qb.toStringAsFixed(2)} '
      '${legal[top].label} $verdict',
    );
  }
  print(
    '\n$n card scenarios: look-ahead picks the better card in $agreeBetter, '
    'the AI\'s in $agreeAi, another in $neither; '
    '${mistakes.length} better by over a point on average',
  );
  final pick = Random(7);
  controls.shuffle(pick);
  final review = [...mistakes, ...controls.take(mistakes.length ~/ 2)]
    ..shuffle(pick);
  stdout.writeln(
    jsonEncode(
      const ScenarioCodec(ProtocolCodec()).encodeFile(
        ScenarioFileDto(aiVersion: file.aiVersion, scenarios: review),
      ),
    ),
  );
}

/// The seat's view at the scenario's decision, with what it buried.
(PlayerViewDto?, List<Card>) _viewAt(ScenarioDto s) {
  const ef = EngineFactory();
  const af = AiFactory();
  final session = ef.createSession(_daily, ef.createShuffler(s.seed));
  final watch = _Watch(
    af.createAi(AiKind.rules, _daily, seed: s.seed + s.seat),
    s.decision,
  );
  final players = [
    for (var i = 0; i < _daily.seatCount; i++)
      af.createPlayer(
        session,
        PlayerId(i),
        i == s.seat
            ? watch
            : af.createAi(AiKind.rules, _daily, seed: s.seed + i),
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
