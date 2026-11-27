import 'card.dart';

/// Engine-private. Events never cross the engine boundary.
sealed class Event {
  const Event();
}

final class HandDealtEvent extends Event {
  const HandDealtEvent({
    required this.hands,
    required this.blind,
    required this.dealerIndex,
  });

  /// By seat.
  final List<List<Card>> hands;
  final List<Card> blind;
  final int dealerIndex;
}

final class PlayerPassedEvent extends Event {
  const PlayerPassedEvent(this.playerIndex);
  final int playerIndex;
}

final class PlayerPickedEvent extends Event {
  const PlayerPickedEvent(this.playerIndex);
  final int playerIndex;
}

final class CardsBuriedEvent extends Event {
  const CardsBuriedEvent({
    required this.playerIndex,
    required this.cards,
    required this.isGoingAlone,
    required this.isPartnerCardBuried,
  });
  final int playerIndex;
  final List<Card> cards;
  final bool isGoingAlone;
  final bool isPartnerCardBuried;
}

final class StealDeclinedEvent extends Event {
  const StealDeclinedEvent(this.playerIndex);
  final int playerIndex;
}

final class BlindStolenEvent extends Event {
  const BlindStolenEvent(this.playerIndex);
  final int playerIndex;
}

final class CardPlayedEvent extends Event {
  const CardPlayedEvent({required this.playerIndex, required this.card});
  final int playerIndex;
  final Card card;
}

final class TrickCollectedEvent extends Event {
  const TrickCollectedEvent();
}

final class GameEndedEvent extends Event {
  const GameEndedEvent();
}
