import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

class _FakeSession implements IGameSession {
  _FakeSession(this.view);

  final PlayerViewDto view;
  final List<CommandDto> submitted = [];

  @override
  PlayerViewDto viewFor(PlayerId id) => view;

  @override
  PlayerViewDto spectatorView() => view;

  @override
  CommandResultDto submit(CommandDto command) {
    submitted.add(command);
    return const Accepted();
  }

  @override
  void addObserver(IGameObserver observer) {}

  @override
  void removeObserver(IGameObserver observer) {}
}

/// Answers each kind of decision with a different, recognisable command.
class _FakeAi implements ISheepheadAi {
  @override
  CommandDto decidePick(PlayerViewDto view) => PickCommandDto(view.id);

  @override
  CommandDto decideBury(PlayerViewDto view) =>
      BuryCommandDto(playerId: view.id, cards: const [], chop: false);

  @override
  CommandDto declareSteal(PlayerViewDto view) => StealCommandDto(view.id);

  @override
  CommandDto decidePlay(PlayerViewDto view) => PlayCardCommandDto(
    playerId: view.id,
    card: const Card(Suit.clubs, Rank.queen),
  );
}

const _id = PlayerId(2);

_FakeSession _sessionShowing(PhaseViewDto phase, {bool isMyTurn = true}) =>
    _FakeSession(
      PlayerViewDto(
        id: _id,
        hand: const [],
        opponents: const [],
        isMyTurnToAct: isMyTurn,
        phase: phase,
      ),
    );

CommandDto? _commandAfter(PhaseViewDto phase, {bool isMyTurn = true}) {
  final session = _sessionShowing(phase, isMyTurn: isMyTurn);
  AiPlayer(session, _id, _FakeAi()).onChanged();
  return session.submitted.singleOrNull;
}

void main() {
  test('asks for a pick decision in the pick phase', () {
    expect(_commandAfter(const PickPhaseViewDto()), isA<PickCommandDto>());
  });

  test('asks for a bury in the bury phase', () {
    expect(
      _commandAfter(const BuryPhaseViewDto(isChopAllowed: true)),
      isA<BuryCommandDto>(),
    );
  });

  test('asks for a steal declaration in the steal phase', () {
    expect(_commandAfter(const StealPhaseViewDto()), isA<StealCommandDto>());
  });

  test('asks for a card in trick play', () {
    expect(
      _commandAfter(const TrickPlayPhaseViewDto()),
      isA<PlayCardCommandDto>(),
    );
  });

  test('stays quiet when it is someone else\'s turn', () {
    expect(_commandAfter(const PickPhaseViewDto(), isMyTurn: false), isNull);
  });

  test('never acts on a result frame', () {
    const results = <PhaseViewDto>[
      AllPassPhaseViewDto(),
      TrickResultPhaseViewDto(
        cardPlayed: Card(Suit.clubs, Rank.ace),
        trickWinnerId: _id,
      ),
      HandResultPhaseViewDto(results: []),
      GameResultPhaseViewDto(standings: []),
    ];
    for (final phase in results) {
      expect(_commandAfter(phase), isNull, reason: '$phase');
    }
  });
}
