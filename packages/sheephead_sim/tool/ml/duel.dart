// Scratch duel: seat "random" plays cards by the learned net (v6 picks,
// buries and steals); the other three are v6. Prints avg points per game.
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'ml_common.dart';

final diag = Platform.environment['DIAG'] != null;
final counts = <String, int>{};
final trust = int.tryParse(Platform.environment['TRUST'] ?? '');

/// v6, but trusting a partner read only at [t] percent or more.
ISheepheadAi _opponent(ISheepheadAi base, int t) {
  final trump = TrumpEvaluator(config.trumpOrder);
  final values = CardValues(trump, TrickResolver(trump));
  final play = PrincipledPlayAdvisor(
    TableReader(
      config,
      values,
      PartnerReader(config, values),
      partnerOddsToTrust: t,
    ),
    [
      const OnlyCard(),
      LeasterPlay(values),
      PickerCashesBoss(values),
      PickerLeadsHighTrump(values),
      PartnerLeadsTrump(values),
      LeadFailAce(values),
      DefenderLeadsFail(values, CardNames(values)),
      DefenderLeadsTrump(values),
      LeadCheapest(values, CardNames(values)),
      SafeSchmear(values, CardNames(values)),
      CoverFriend(values),
      GiveLittleToFriend(values, CardNames(values)),
      WinCheaply(values),
      KeepHighTrump(values),
      ThrowCheapest(values, CardNames(values)),
    ],
  );
  return PlayOverrideAi(base, (v) => play.advise(v)!.command);
}

class _Factory implements IAiFactory {
  _Factory(this.net);
  final Mlp? net;
  static const _base = AiFactory();
  final _reader = tableReader();
  @override
  ISheepheadAi createAi(AiKind kind, GameConfig c, {required int seed}) {
    final base = _base.createAi(AiKind.rules, c, seed: seed);
    if (kind != AiKind.random)
      return trust == null ? base : _opponent(base, trust!);
    if (net == null) return base;
    return PlayOverrideAi(base, (v) {
      final p = v.phase as TrickPlayPhaseViewDto;
      if (p.legalCards.length == 1) return base.decidePlay(v);
      final f = encode(v, p, _reader.read(v, p));
      final q = [for (final x in f) (x.clamp(0, 1) * 255).round() / 255];
      final out = net!.forward(q);
      var best = p.legalCards.first;
      for (final card in p.legalCards) {
        if (out[cardIndex[card]!] > out[cardIndex[best]!]) best = card;
      }
      if (diag) {
        final mine = (base.decidePlay(v) as PlayCardCommandDto).card;
        final role = v.isIPicker || v.isIStealer
            ? 'picker'
            : v.isIPartner
            ? 'partner'
            : 'defender';
        final pos = p.trick.isEmpty ? 'lead' : 'follow${p.trick.length}';
        String k(Card c) => config.trumpOrder.contains(c) ? 'T' : 'F';
        final key = mine == best
            ? '$role $pos same'
            : '$role $pos v6:${k(mine)} net:${k(best)}';
        counts[key] = (counts[key] ?? 0) + 1;
      }
      return PlayCardCommandDto(playerId: v.id, card: best);
    });
  }

  @override
  IGameObserver createPlayer(IGameSession s, PlayerId id, ISheepheadAi ai) =>
      _base.createPlayer(s, id, ai);
  @override
  IAdvisor createAdvisor(GameConfig c) => _base.createAdvisor(c);

  @override
  IEqualCards createEqualCards(GameConfig c) => _base.createEqualCards(c);
}

void main(List<String> a) {
  final r =
      SimulationRunner(
        const EngineFactory(),
        _Factory(a[0] == 'v6' ? null : Mlp.load(a[0])),
      ).run(
        SimulationRequestDto(
          config: config,
          seats: Platform.environment['FLIP'] != null
              ? const [
                  AiKind.rules,
                  AiKind.random,
                  AiKind.random,
                  AiKind.random,
                ]
              : const [AiKind.random, AiKind.rules, AiKind.rules, AiKind.rules],
          games: int.parse(a[1]),
          seed: int.parse(a[2]),
        ),
      );
  final c = r.standings.firstWhere(
    (s) =>
        s.kind ==
        (Platform.environment['FLIP'] != null ? AiKind.rules : AiKind.random),
  );
  stdout.writeln(c.totalPoints / c.seatsPlayed);
  if (diag) {
    for (final e
        in (counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) {
      stdout.writeln('${e.key}\t${e.value}');
    }
  }
}
