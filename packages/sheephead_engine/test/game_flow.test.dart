import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/dealer.interface.dart';
import 'package:sheephead_engine/src/event.dart';
import 'package:sheephead_engine/src/game_flow.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:sheephead_engine/src/trick_auto_player.interface.dart';
import 'package:test/test.dart';

class _FakeDealer implements IDealer {
  @override
  HandDealtEvent deal({required int dealerIndex}) => HandDealtEvent(
    hands: const [],
    blind: const [],
    dealerIndex: dealerIndex,
  );
}

class _FakeAutoPlayer implements ITrickAutoPlayer {
  _FakeAutoPlayer([this.event]);
  final TrickAutoPlayedEvent? event;

  @override
  TrickAutoPlayedEvent? next(MasterGameState state) => event;
}

void main() {
  final flow = GameFlow(
    GameConfig.spitzer4(roundsPerGame: 2),
    _FakeDealer(),
    _FakeAutoPlayer(),
  );

  test('a session that has not dealt yet deals with seat 0 as dealer', () {
    final event = flow.next(const MasterGameState());
    expect((event as HandDealtEvent).dealerIndex, 0);
  });

  test('a passed-out hand is redealt by the same dealer', () {
    final event = flow.next(
      const MasterGameState(phase: InternalPhase.allPass, dealerIndex: 2),
    );
    expect((event as HandDealtEvent).dealerIndex, 2);
  });

  test('a finished trick is collected', () {
    final event = flow.next(
      const MasterGameState(phase: InternalPhase.trickResult),
    );
    expect(event, isA<TrickCollectedEvent>());
  });

  test('a trick the engine can play itself is played instead of waiting', () {
    // Given
    const autoPlayed = TrickAutoPlayedEvent(plays: []);
    final autoFlow = GameFlow(
      GameConfig.spitzer4(),
      _FakeDealer(),
      _FakeAutoPlayer(autoPlayed),
    );

    // When
    final event = autoFlow.next(
      const MasterGameState(phase: InternalPhase.trickResult),
    );

    // Then
    expect(event, same(autoPlayed));
  });

  test('after a settled hand the deal passes to the left', () {
    final event = flow.next(
      const MasterGameState(
        phase: InternalPhase.handResult,
        dealerIndex: 2,
        handsPlayed: 3,
      ),
    );
    expect((event as HandDealtEvent).dealerIndex, 3);
  });

  test('the deal wraps around the table', () {
    final event = flow.next(
      const MasterGameState(
        phase: InternalPhase.handResult,
        dealerIndex: 3,
        handsPlayed: 4,
      ),
    );
    expect((event as HandDealtEvent).dealerIndex, 0);
  });

  test('the hand before the last is still followed by a deal', () {
    final event = flow.next(
      const MasterGameState(phase: InternalPhase.handResult, handsPlayed: 7),
    );
    expect(event, isA<HandDealtEvent>());
  });

  test('the game ends once rounds × players hands are played', () {
    final event = flow.next(
      const MasterGameState(phase: InternalPhase.handResult, handsPlayed: 8),
    );
    expect(event, isA<GameEndedEvent>());
  });

  test('the game rests wherever a player has to act, and when over', () {
    for (final phase in [
      InternalPhase.pick,
      InternalPhase.bury,
      InternalPhase.steal,
      InternalPhase.trickPlay,
      InternalPhase.gameResult,
    ]) {
      expect(flow.next(MasterGameState(phase: phase)), isNull);
    }
  });
}
