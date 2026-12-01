import 'package:sheephead_engine/sheephead_engine.dart';

import 'stacked_shuffler.dart';

/// Drives a real session through its public contract for tests, and records
/// every snapshot seat 0 was shown.
class Table implements IGameObserver {
  Table(this.session, {this.seats = 4}) {
    session.addObserver(this);
  }

  factory Table.dealt(List<String> deals, {GameConfig? config}) => Table(
    const EngineFactory().createSession(
      config ?? GameConfig.spitzer4(),
      StackedShuffler(deals),
    ),
    seats: config?.seatCount ?? 4,
  );

  final IGameSession session;

  /// Seats at the table (five when the dealer sits).
  final int seats;
  final List<PlayerViewDto> snapshots = [];

  @override
  void onChanged() => snapshots.add(view(0));

  PlayerViewDto view(int seat) => session.viewFor(PlayerId(seat));

  PhaseViewDto get phase => view(0).phase;

  /// The names of the phases seat 0 was shown, in order.
  List<String> get phaseNames => [
    for (final snapshot in snapshots)
      snapshot.phase.runtimeType.toString().replaceAll('PhaseViewDto', ''),
  ];

  /// The seat the engine is waiting on, or null when the game is over.
  int? get acting {
    for (var seat = 0; seat < seats; seat++) {
      if (view(seat).isMyTurnToAct) return seat;
    }
    return null;
  }

  CommandResultDto pass(int seat) => session.submit(PassCommandDto(seat.id));

  CommandResultDto pick(int seat) => session.submit(PickCommandDto(seat.id));

  CommandResultDto bury(int seat, List<Card> cards, {bool chop = false}) =>
      session.submit(
        BuryCommandDto(playerId: seat.id, cards: cards, chop: chop),
      );

  CommandResultDto steal(int seat) => session.submit(StealCommandDto(seat.id));

  CommandResultDto decline(int seat) =>
      session.submit(DeclineStealCommandDto(seat.id));

  CommandResultDto play(int seat, Card card) =>
      session.submit(PlayCardCommandDto(playerId: seat.id, card: card));

  void everyonePasses() {
    for (var i = 0; i < 4; i++) {
      pass(acting!);
    }
  }

  void declineAllSteals() {
    while (phase is StealPhaseViewDto) {
      decline(acting!);
    }
  }

  /// The acting player plays the first card they legally can.
  void playOneCard() {
    final seat = acting!;
    final phase = view(seat).phase as TrickPlayPhaseViewDto;
    play(seat, phase.legalCards.first);
  }

  void playOneTrick() {
    for (var i = 0; i < 4; i++) {
      playOneCard();
    }
  }

  void playOutHand() {
    for (var i = 0; i < 6; i++) {
      playOneTrick();
    }
  }

  /// The first player to act picks, buries their last two cards and nobody
  /// steals; then every trick is played with first-legal-card play.
  void playWholeHand() {
    final picker = acting!;
    pick(picker);
    bury(picker, view(picker).hand.sublist(6));
    declineAllSteals();
    playOutHand();
  }

  SeatedPlayer seen(int seat, {required int by}) =>
      view(by).opponents.firstWhere((o) => o.id.value == seat);
}

extension on int {
  PlayerId get id => PlayerId(this);
}
