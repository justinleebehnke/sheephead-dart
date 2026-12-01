import 'card.dart';
import 'trick_play.dart';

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

/// The engine collects the trick just taken and plays the next one itself,
/// because its outcome is certain: it is the last trick, or
/// [layingDownIndex] lays down.
final class TrickAutoPlayedEvent extends Event {
  const TrickAutoPlayedEvent({required this.plays, this.layingDownIndex});
  final List<TrickPlay> plays;
  final int? layingDownIndex;
}

final class GameEndedEvent extends Event {
  const GameEndedEvent();
}
