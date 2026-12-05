// Scratch: labels steal and chop decisions for fitting a count to them,
// the way pick_label.dart does for picks. For each seed and seat, v10 plays
// a one-hand game (GameConfig.daily()); at each steal offer and each bury
// where a chop is allowed, the hand is played again with that one choice
// flipped. One CSV line per decision:
//
//   steal,seed,seat,myPos,pickerPos,cards,aiSteal,stealPoints,declinePoints
//   chop,seed,seat,myPos,kept,buried,aiChop,chopPoints,noChopPoints
//
// Positions count from the dealer's left (0) to the dealer (3); cards are
// "suit:rank" joined by spaces; kept is the six cards left after the bury.
//
//   dart run tool/ml/choice_label.dart <first seed> <count> > choices.csv
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'v11_rules.dart';

const _engines = EngineFactory();
const _ais = AiFactory();

String _cards(Iterable<Card> cards) =>
    cards.map((c) => '${c.suit.name}:${c.rank.name}').join(' ');

/// A decision of the watched seat: its view and what v10 chose.
class _Moment {
  _Moment(this.view, this.choice, this.views);
  final PlayerViewDto view;
  final CommandDto choice;

  /// Every seat's view at that moment, to tell who picked.
  final List<PlayerViewDto> views;
}

/// v10 for the watched seat, except at decision [_forceAt], where [_flip]
/// is played instead; notes every decision.
class _Watched implements ISheepheadAi {
  _Watched(this._ai, this._forceAt, this._flip);
  final ISheepheadAi _ai;
  final int? _forceAt;
  final CommandDto Function(CommandDto)? _flip;
  late IGameSession session;
  final moments = <_Moment>[];

  CommandDto _decide(PlayerViewDto view, CommandDto choice) {
    final i = moments.length;
    moments.add(
      _Moment(view, choice, [
        for (var s = 0; s < 4; s++) session.viewFor(PlayerId(s)),
      ]),
    );
    return i == _forceAt ? _flip!(choice) : choice;
  }

  @override
  CommandDto decidePick(PlayerViewDto v) => _decide(v, _ai.decidePick(v));
  @override
  CommandDto decideBury(PlayerViewDto v) => _decide(v, _ai.decideBury(v));
  @override
  CommandDto declareSteal(PlayerViewDto v) => _decide(v, _ai.declareSteal(v));
  @override
  CommandDto decidePlay(PlayerViewDto v) => _decide(v, _ai.decidePlay(v));
}

/// Plays the hand; the watched seat's points (null if the game stalled,
/// e.g. a flipped choice the engine refused), and its decisions.
(int?, List<_Moment>) _play(
  GameConfig config,
  int seed,
  int seat, {
  int? forceAt,
  CommandDto Function(CommandDto)? flip,
}) {
  final session = _engines.createSession(config, _engines.createShuffler(seed));
  final watched = _Watched(
    v11(_ais.createAi(AiKind.rules, config, seed: seed + seat)),
    forceAt,
    flip,
  )..session = session;
  final players = [
    for (var i = 0; i < 4; i++)
      _ais.createPlayer(
        session,
        PlayerId(i),
        i == seat
            ? watched
            : v11(_ais.createAi(AiKind.rules, config, seed: seed + i)),
      ),
  ];
  players.forEach(session.addObserver);
  for (final p in players) {
    p.onChanged();
  }
  final points = switch (session.viewFor(PlayerId(seat)).phase) {
    GameResultPhaseViewDto(:final standings) =>
      standings.firstWhere((s) => s.id == PlayerId(seat)).runningTotal,
    _ => null,
  };
  return (points, watched.moments);
}

void main(List<String> args) {
  final first = int.parse(args[0]);
  final count = int.parse(args[1]);
  final config = GameConfig.daily();
  for (var seed = first; seed < first + count; seed++) {
    for (var seat = 0; seat < 4; seat++) {
      final (aiPoints, moments) = _play(config, seed, seat);
      if (aiPoints == null) continue;
      for (final (i, m) in moments.indexed) {
        final dealer = m.views.indexWhere((v) => v.isIDealer);
        int pos(int s) => (s - dealer - 1) % 4;
        switch ((m.view.phase, m.choice)) {
          case (StealPhaseViewDto(), final choice):
            final picker = m.views.indexWhere((v) => v.isIPicker);
            if (picker < 0) continue;
            final steals = choice is StealCommandDto;
            final (other, _) = _play(
              config,
              seed,
              seat,
              forceAt: i,
              flip: (c) => c is StealCommandDto
                  ? DeclineStealCommandDto(PlayerId(seat))
                  : StealCommandDto(PlayerId(seat)),
            );
            if (other == null) continue;
            stdout.writeln(
              'steal,$seed,$seat,${pos(seat)},${pos(picker)},'
              '${_cards(m.view.hand)},${steals ? 1 : 0},'
              '${steals ? aiPoints : other},${steals ? other : aiPoints}',
            );
          case (
            BuryPhaseViewDto(:final isChopAllowed, :final announcedBuryCards),
            BuryCommandDto(:final cards, :final chop),
          ):
            if (!isChopAllowed) continue;
            if (cards.any(announcedBuryCards.contains)) continue;
            final (other, _) = _play(
              config,
              seed,
              seat,
              forceAt: i,
              flip: (c) => BuryCommandDto(
                playerId: PlayerId(seat),
                cards: cards,
                chop: !chop,
              ),
            );
            if (other == null) continue;
            final kept = m.view.hand.where((c) => !cards.contains(c));
            stdout.writeln(
              'chop,$seed,$seat,${pos(seat)},${_cards(kept)},'
              '${_cards(cards)},${chop ? 1 : 0},'
              '${chop ? aiPoints : other},${chop ? other : aiPoints}',
            );
          default:
            break;
        }
      }
    }
  }
}
