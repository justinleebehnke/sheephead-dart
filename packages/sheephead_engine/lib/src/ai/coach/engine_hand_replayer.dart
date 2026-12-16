import '../../command.dto.dart';
import '../../engine_factory.interface.dart';
import '../../game_config.dart';
import '../../phase_view.dto.dart';
import '../../player_id.dart';
import '../../player_view.dto.dart';
import '../advisor.interface.dart';
import '../principles/equal_cards.interface.dart';
import '../ai_factory.interface.dart';
import '../ai_kind.dart';
import '../sheephead_ai.interface.dart';
import 'hand_replay.dto.dart';
import 'hand_replayer.interface.dart';

/// Replays a one-hand game on the real engine, the rules AI in every seat
/// seeded `seed + seat` (as at a daily table), so the AI's choices are the
/// ones the player was measured against.
class EngineHandReplayer implements IHandReplayer {
  const EngineHandReplayer(this._engines, this._ais);

  final IEngineFactory _engines;
  final IAiFactory _ais;

  @override
  HandReplayDto replay(
    GameConfig config,
    int seed,
    int seat,
    List<CommandDto> moves, {
    int? switchAt,
  }) {
    final session = _engines.createSession(
      config,
      _engines.createShuffler(seed),
    );
    ISheepheadAi aiFor(int i) =>
        _ais.createAi(AiKind.rules, config, seed: seed + i);
    final watched = _Watched(
      aiFor(seat),
      _ais.createAdvisor(config),
      _ais.createEqualCards(config),
      moves,
      switchAt,
    );
    final players = [
      for (var i = 0; i < config.seatCount; i++)
        _ais.createPlayer(session, PlayerId(i), i == seat ? watched : aiFor(i)),
    ];
    players.forEach(session.addObserver);
    for (final player in players) {
      player.onChanged();
    }
    final points = switch (session.viewFor(PlayerId(seat)).phase) {
      GameResultPhaseViewDto(:final standings) =>
        standings.firstWhere((s) => s.id == PlayerId(seat)).runningTotal,
      _ => 0,
    };
    return HandReplayDto(points: points, decisions: watched.decisions);
  }
}

/// Plays the player's moves (until [_switchAt], if set), the AI's after;
/// notes at each decision what the AI would have done.
class _Watched implements ISheepheadAi {
  _Watched(this._ai, this._advisor, this._equal, this._moves, this._switchAt);

  final ISheepheadAi _ai;
  final IAdvisor _advisor;
  final IEqualCards _equal;
  final List<CommandDto> _moves;
  final int? _switchAt;
  final decisions = <ReplayedDecisionDto>[];

  CommandDto _decide(
    PlayerViewDto view,
    CommandDto aiChoice,
    List<CommandDto> options,
  ) {
    final i = decisions.length;
    final switchAt = _switchAt;
    final isOwn = i < _moves.length && (switchAt == null || i < switchAt);
    final played = isOwn ? _moves[i] : aiChoice;
    final advice = _advisor.advise(view);
    final explains = advice != null && _same(advice.command, aiChoice);
    decisions.add(
      ReplayedDecisionDto(
        played: played,
        aiChoice: aiChoice,
        isAsAi: _same(played, aiChoice) || _isEqual(played, aiChoice, view),
        summary: explains ? advice.summary : '',
        reasons: explains ? advice.reasons : const [],
        options: options,
      ),
    );
    return played;
  }

  /// A card equal to the AI's (see [IEqualCards]) does what the AI's does.
  bool _isEqual(CommandDto played, CommandDto aiChoice, PlayerViewDto view) =>
      switch ((played, aiChoice)) {
        (
          PlayCardCommandDto(card: final x),
          PlayCardCommandDto(card: final y),
        ) =>
          _equal.equalTo(y, view).contains(x),
        _ => false,
      };

  static bool _same(CommandDto a, CommandDto b) => switch ((a, b)) {
    (PickCommandDto(), PickCommandDto()) ||
    (PassCommandDto(), PassCommandDto()) ||
    (StealCommandDto(), StealCommandDto()) ||
    (DeclineStealCommandDto(), DeclineStealCommandDto()) => true,
    (PlayCardCommandDto(card: final x), PlayCardCommandDto(card: final y)) =>
      x == y,
    (
      BuryCommandDto(cards: final x, chop: final xChop),
      BuryCommandDto(cards: final y, chop: final yChop),
    ) =>
      xChop == yChop && x.toSet().containsAll(y) && y.toSet().containsAll(x),
    _ => false,
  };

  @override
  CommandDto decidePick(PlayerViewDto view) => _decide(
    view,
    _ai.decidePick(view),
    [PickCommandDto(view.id), PassCommandDto(view.id)],
  );

  @override
  CommandDto decideBury(PlayerViewDto view) =>
      _decide(view, _ai.decideBury(view), _buries(view));

  @override
  CommandDto declareSteal(PlayerViewDto view) => _decide(
    view,
    _ai.declareSteal(view),
    [DeclineStealCommandDto(view.id), StealCommandDto(view.id)],
  );

  @override
  CommandDto decidePlay(PlayerViewDto view) =>
      _decide(view, _ai.decidePlay(view), switch (view.phase) {
        TrickPlayPhaseViewDto(:final legalCards) => [
          for (final card in legalCards)
            PlayCardCommandDto(playerId: view.id, card: card),
        ],
        _ => const [],
      });

  /// Every pair of cards to bury: a pair holding an announced card always
  /// goes alone; any other pair with or without a chop, where one is
  /// allowed.
  static List<CommandDto> _buries(PlayerViewDto view) {
    final phase = view.phase;
    if (phase is! BuryPhaseViewDto) return const [];
    final hand = view.hand;
    return [
      for (var a = 0; a < hand.length; a++)
        for (var b = a + 1; b < hand.length; b++)
          for (final chop in [false, true])
            if (phase.announcedBuryCards.contains(hand[a]) ||
                    phase.announcedBuryCards.contains(hand[b])
                ? chop
                : !chop || phase.isChopAllowed)
              BuryCommandDto(
                playerId: view.id,
                cards: [hand[a], hand[b]],
                chop: chop,
              ),
    ];
  }
}
