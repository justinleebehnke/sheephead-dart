import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/command_interpreter.dart';
import 'package:sheephead_engine/src/command_interpreter.interface.dart';
import 'package:sheephead_engine/src/event.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

class _FakePlayRules implements ICardPlayRules {
  List<Card> legal = const [];

  @override
  List<Card> legalCards(List<Card> hand, List<TrickPlay> trick) => legal;
}

void main() {
  late _FakePlayRules playRules;
  late CommandInterpreter interpreter;

  setUp(() {
    playRules = _FakePlayRules();
    interpreter = CommandInterpreter(GameConfig.spitzer4(), playRules);
  });

  String? refusal(MasterGameState state, CommandDto command) =>
      switch (interpreter.interpret(state, command)) {
        Refusal(:final reason) => reason,
        Outcome() => null,
      };

  Event? event(MasterGameState state, CommandDto command) =>
      switch (interpreter.interpret(state, command)) {
        Refusal() => null,
        Outcome(:final event) => event,
      };

  group('pass and pick', () {
    const picking = MasterGameState(phase: InternalPhase.pick, actingIndex: 2);

    test('a pass in turn becomes a passed event', () {
      final e = event(picking, const PassCommandDto(PlayerId(2)));
      expect((e as PlayerPassedEvent).playerIndex, 2);
    });

    test('a pick in turn becomes a picked event', () {
      final e = event(picking, const PickCommandDto(PlayerId(2)));
      expect((e as PlayerPickedEvent).playerIndex, 2);
    });

    test('out of turn is refused', () {
      const reason = 'Not your turn to pick or pass';
      expect(refusal(picking, const PassCommandDto(PlayerId(1))), reason);
      expect(refusal(picking, const PickCommandDto(PlayerId(1))), reason);
    });

    test('outside the pick phase is refused', () {
      const burying = MasterGameState(
        phase: InternalPhase.bury,
        actingIndex: 2,
      );
      expect(
        refusal(burying, const PassCommandDto(PlayerId(2))),
        'Not in pick phase',
      );
      expect(
        refusal(burying, const PickCommandDto(PlayerId(2))),
        'Not in pick phase',
      );
    });
  });

  group('bury', () {
    MasterGameState burying(String pickerHand) => MasterGameState(
      phase: InternalPhase.bury,
      actingIndex: 1,
      pickerIndex: 1,
      hands: [const [], cards(pickerHand), const [], const []],
    );

    BuryCommandDto bury(String buried, {bool chop = false, int seat = 1}) =>
        BuryCommandDto(
          playerId: PlayerId(seat),
          cards: cards(buried),
          chop: chop,
        );

    final plain = burying('QC 7D QS QH AC AS 9D 8D');
    final holdingJack = burying('QC 7D QS QH AC AS JD 8D');

    test('two cards from the hand are buried', () {
      final e = event(plain, bury('AC AS')) as CardsBuriedEvent;
      expect(e.playerIndex, 1);
      expect(e.cards, cards('AC AS'));
      expect(e.isGoingAlone, isFalse);
    });

    test('a chop makes the picker go alone', () {
      final e = event(plain, bury('AC AS', chop: true)) as CardsBuriedEvent;
      expect(e.isGoingAlone, isTrue);
    });

    test('outside the bury phase is refused', () {
      const picking = MasterGameState(phase: InternalPhase.pick);
      expect(refusal(picking, bury('AC AS')), 'Not in bury phase');
    });

    test('only the picker may bury', () {
      expect(
        refusal(plain, bury('AC AS', seat: 2)),
        'Only the picker may bury',
      );
    });

    test('one card is too few', () {
      expect(refusal(plain, bury('AC')), 'Must bury exactly 2 cards');
    });

    test('three cards are too many', () {
      expect(refusal(plain, bury('AC AS 9D')), 'Must bury exactly 2 cards');
    });

    test('the same card twice is refused', () {
      expect(refusal(plain, bury('AC AC')), 'Cannot bury the same card twice');
    });

    test('a card not in the hand is refused', () {
      expect(refusal(plain, bury('AC KH')), 'Card K♥ is not in your hand');
    });

    test('burying the J♦ silently is refused', () {
      expect(
        refusal(holdingJack, bury('JD 8D')),
        'Must announce when burying J♦',
      );
    });

    test('burying the J♦ with the announcement goes alone', () {
      final e =
          event(holdingJack, bury('JD 8D', chop: true)) as CardsBuriedEvent;
      expect(e.isGoingAlone, isTrue);
    });

    test('chopping while keeping the J♦ is refused', () {
      expect(
        refusal(holdingJack, bury('AC AS', chop: true)),
        'Cannot chop while holding J♦',
      );
    });

    test('keeping the J♦ without chopping is fine', () {
      expect(refusal(holdingJack, bury('AC AS')), isNull);
    });
  });

  group('steal', () {
    const offering = MasterGameState(
      phase: InternalPhase.steal,
      actingIndex: 3,
    );

    test('accepting in turn becomes a stolen event', () {
      final e = event(offering, const StealCommandDto(PlayerId(3)));
      expect((e as BlindStolenEvent).playerIndex, 3);
    });

    test('declining in turn becomes a declined event', () {
      final e = event(offering, const DeclineStealCommandDto(PlayerId(3)));
      expect((e as StealDeclinedEvent).playerIndex, 3);
    });

    test('out of turn is refused', () {
      const reason = 'Not your turn to steal';
      expect(refusal(offering, const StealCommandDto(PlayerId(0))), reason);
      expect(
        refusal(offering, const DeclineStealCommandDto(PlayerId(0))),
        reason,
      );
    });

    test('outside the steal phase is refused', () {
      const playing = MasterGameState(
        phase: InternalPhase.trickPlay,
        actingIndex: 3,
      );
      expect(
        refusal(playing, const StealCommandDto(PlayerId(3))),
        'Not in steal phase',
      );
    });
  });

  group('play a card', () {
    final playing = MasterGameState(
      phase: InternalPhase.trickPlay,
      actingIndex: 0,
      hands: [cards('QC 9S'), const [], const [], const []],
    );

    PlayCardCommandDto play(String text, {int seat = 0}) =>
        PlayCardCommandDto(playerId: PlayerId(seat), card: card(text));

    test('a legal card in turn becomes a played event', () {
      playRules.legal = cards('QC');
      final e = event(playing, play('QC')) as CardPlayedEvent;
      expect(e.playerIndex, 0);
      expect(e.card, card('QC'));
    });

    test('a card the rules disallow is refused', () {
      playRules.legal = cards('QC');
      expect(refusal(playing, play('9S')), 'Must follow suit');
    });

    test('a card not in the hand is refused', () {
      playRules.legal = cards('AH');
      expect(refusal(playing, play('AH')), 'Card A♥ is not in your hand');
    });

    test('out of turn is refused', () {
      expect(refusal(playing, play('QC', seat: 1)), 'Not your turn to play');
    });

    test('outside trick play is refused', () {
      const picking = MasterGameState(phase: InternalPhase.pick);
      expect(refusal(picking, play('QC')), 'Not in trick play phase');
    });
  });
}
