import 'card_play_rules.interface.dart';
import 'command.dto.dart';
import 'command_interpreter.interface.dart';
import 'event.dart';
import 'game_config.dart';
import 'master_game_state.dart';

class CommandInterpreter implements ICommandInterpreter {
  const CommandInterpreter(this._config, this._playRules);

  final GameConfig _config;
  final ICardPlayRules _playRules;

  @override
  Interpretation interpret(MasterGameState state, CommandDto command) {
    return switch (command) {
      PassCommandDto c =>
        _refusePickTurn(state, c.playerId.value) ??
            Outcome(PlayerPassedEvent(c.playerId.value)),
      PickCommandDto c =>
        _refusePickTurn(state, c.playerId.value) ??
            Outcome(PlayerPickedEvent(c.playerId.value)),
      BuryCommandDto c => _bury(state, c),
      StealCommandDto c =>
        _refuseStealTurn(state, c.playerId.value) ??
            Outcome(BlindStolenEvent(c.playerId.value)),
      DeclineStealCommandDto c =>
        _refuseStealTurn(state, c.playerId.value) ??
            Outcome(StealDeclinedEvent(c.playerId.value)),
      PlayCardCommandDto c => _play(state, c),
    };
  }

  Refusal? _refusePickTurn(MasterGameState state, int seat) {
    if (state.phase != InternalPhase.pick) {
      return const Refusal('Not in pick phase');
    }
    if (seat != state.actingIndex) {
      return const Refusal('Not your turn to pick or pass');
    }
    return null;
  }

  Refusal? _refuseStealTurn(MasterGameState state, int seat) {
    if (state.phase != InternalPhase.steal) {
      return const Refusal('Not in steal phase');
    }
    if (seat != state.actingIndex) {
      return const Refusal('Not your turn to steal');
    }
    return null;
  }

  Interpretation _bury(MasterGameState state, BuryCommandDto command) {
    final seat = command.playerId.value;
    if (state.phase != InternalPhase.bury) {
      return const Refusal('Not in bury phase');
    }
    if (seat != state.pickerIndex) {
      return const Refusal('Only the picker may bury');
    }
    if (command.cards.length != _config.blindSize) {
      return Refusal('Must bury exactly ${_config.blindSize} cards');
    }
    if (command.cards.toSet().length != command.cards.length) {
      return const Refusal('Cannot bury the same card twice');
    }
    final hand = state.hands[seat];
    for (final card in command.cards) {
      if (!hand.contains(card)) {
        return Refusal('Card ${card.label} is not in your hand');
      }
    }
    final partnerCard = _config.partnerCard;
    final isBuryingPartnerCard = command.cards.contains(partnerCard);
    if (isBuryingPartnerCard && !command.chop) {
      return Refusal('Must announce when burying ${partnerCard.label}');
    }
    if (command.chop && !isBuryingPartnerCard && hand.contains(partnerCard)) {
      return Refusal('Cannot chop while holding ${partnerCard.label}');
    }
    return Outcome(
      CardsBuriedEvent(
        playerIndex: seat,
        cards: command.cards,
        isGoingAlone: command.chop,
        isPartnerCardBuried: isBuryingPartnerCard,
      ),
    );
  }

  Interpretation _play(MasterGameState state, PlayCardCommandDto command) {
    final seat = command.playerId.value;
    if (state.phase != InternalPhase.trickPlay) {
      return const Refusal('Not in trick play phase');
    }
    if (seat != state.actingIndex) {
      return const Refusal('Not your turn to play');
    }
    final hand = state.hands[seat];
    if (!hand.contains(command.card)) {
      return Refusal('Card ${command.card.label} is not in your hand');
    }
    final legal = _playRules.legalCards(hand, state.currentTrick);
    if (!legal.contains(command.card)) {
      return const Refusal('Must follow suit');
    }
    return Outcome(CardPlayedEvent(playerIndex: seat, card: command.card));
  }
}
