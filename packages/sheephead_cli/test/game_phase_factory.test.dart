import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

void main() {
  late BurySelection selection;

  setUp(() => selection = BurySelection());

  PlayerViewDto viewFor(PhaseViewDto phase) => PlayerViewDto(
    id: const PlayerId(0),
    hand: const [],
    opponents: const [],
    isMyTurnToAct: true,
    phase: phase,
  );

  test('PickPhaseViewDto selects PickPassPhase', () {
    expect(
      GamePhaseFactory(selection).create(viewFor(const PickPhaseViewDto())),
      isA<PickPassPhase>(),
    );
  });

  test('AllPassPhaseViewDto selects AllPassPhase', () {
    expect(
      GamePhaseFactory(selection).create(viewFor(const AllPassPhaseViewDto())),
      isA<AllPassPhase>(),
    );
  });

  test('BuryPhaseViewDto with no stored selection selects BuryPhase', () {
    expect(
      GamePhaseFactory(
        selection,
      ).create(viewFor(const BuryPhaseViewDto(isChopAllowed: true))),
      isA<BuryPhase>(),
    );
  });

  test('BuryPhaseViewDto with a stored selection selects ChopPhase', () {
    selection.cards = [
      const Card(Suit.clubs, Rank.queen),
      const Card(Suit.spades, Rank.ace),
    ];
    expect(
      GamePhaseFactory(
        selection,
      ).create(viewFor(const BuryPhaseViewDto(isChopAllowed: true))),
      isA<ChopPhase>(),
    );
  });

  test('StealPhaseViewDto selects StealPhase', () {
    expect(
      GamePhaseFactory(selection).create(viewFor(const StealPhaseViewDto())),
      isA<StealPhase>(),
    );
  });

  test('TrickPlayPhaseViewDto selects TrickPlayPhase', () {
    expect(
      GamePhaseFactory(
        selection,
      ).create(viewFor(const TrickPlayPhaseViewDto())),
      isA<TrickPlayPhase>(),
    );
  });

  test('TrickResultPhaseViewDto selects TrickResultPhase', () {
    expect(
      GamePhaseFactory(selection).create(
        viewFor(
          const TrickResultPhaseViewDto(
            cardPlayed: Card(Suit.clubs, Rank.queen),
            trickWinnerId: PlayerId(2),
          ),
        ),
      ),
      isA<TrickResultPhase>(),
    );
  });

  test('LeasterResultPhaseViewDto selects LeasterResultPhase', () {
    expect(
      GamePhaseFactory(selection).create(
        viewFor(const LeasterResultPhaseViewDto(results: [], blind: [])),
      ),
      isA<LeasterResultPhase>(),
    );
  });

  test('HandResultPhaseViewDto selects HandResultPhase', () {
    expect(
      GamePhaseFactory(
        selection,
      ).create(viewFor(const HandResultPhaseViewDto(results: []))),
      isA<HandResultPhase>(),
    );
  });

  test('GameResultPhaseViewDto selects GameResultPhase', () {
    expect(
      GamePhaseFactory(
        selection,
      ).create(viewFor(const GameResultPhaseViewDto(standings: []))),
      isA<GameResultPhase>(),
    );
  });

  test('entering GameResultPhase clears a stale bury selection', () {
    selection.cards = [
      const Card(Suit.clubs, Rank.queen),
      const Card(Suit.spades, Rank.ace),
    ];
    GamePhaseFactory(
      selection,
    ).create(viewFor(const GameResultPhaseViewDto(standings: [])));
    expect(selection.cards, isNull);
  });

  test('entering HandResultPhase clears a stale bury selection', () {
    selection.cards = [
      const Card(Suit.clubs, Rank.queen),
      const Card(Suit.spades, Rank.ace),
    ];
    GamePhaseFactory(
      selection,
    ).create(viewFor(const HandResultPhaseViewDto(results: [])));
    expect(selection.cards, isNull);
  });

  test('entering the pick phase clears a stale bury selection', () {
    selection.cards = [const Card(Suit.clubs, Rank.queen)];
    GamePhaseFactory(selection).create(viewFor(const PickPhaseViewDto()));
    expect(selection.cards, isNull);
  });
}
