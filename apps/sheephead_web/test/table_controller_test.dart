@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/feedback_sender.interface.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
import 'package:sheephead_web/src/table_controller.dart';
import 'package:sheephead_web/src/table_events.dart';

PlayerViewDto _view(PhaseViewDto phase) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: const [],
  isMyTurnToAct: true,
  phase: phase,
);

const _trickResult = TrickResultPhaseViewDto(
  cardPlayed: Card(Suit.clubs, Rank.ace),
  trickWinnerId: PlayerId(1),
);

/// Another player's move, seen by this player.
PlayerViewDto theirs(PhaseViewDto phase) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: const [],
  isMyTurnToAct: false,
  phase: phase,
);

class _FakeSender implements IFeedbackSender {
  final sent = <Map<String, Object?>>[];

  @override
  Future<String?> send(Map<String, Object?> report) async {
    sent.add(report);
    return 'r1';
  }
}

class _FakeStore implements ISettingsStore {
  _FakeStore([this.saved]);
  String? saved;

  @override
  String? load() => saved;

  @override
  void save(String json) => saved = json;
}

class _FakeClient implements IGameClient {
  final _views = StreamController<PlayerViewDto>.broadcast(sync: true);
  final status_ = StreamController<String?>.broadcast(sync: true);
  CommandResultDto answer = const Accepted();
  final submitted = <CommandDto>[];
  bool closed = false;

  @override
  // A neutral start, not a fresh deal: the deal's own hold is tested apart.
  PlayerViewDto view = _view(const TrickPlayPhaseViewDto());

  @override
  Stream<PlayerViewDto> get views => _views.stream;

  @override
  Stream<String?> get status => status_.stream;

  void show(PhaseViewDto phase) => _views.add(view = _view(phase));

  void push(PlayerViewDto next) => _views.add(view = next);

  @override
  Future<CommandResultDto> submit(CommandDto command) async {
    submitted.add(command);
    return answer;
  }

  final seats_ = StreamController<List<TableSeatDto>>.broadcast(sync: true);
  final seatAiRequests = <int>[];

  @override
  Stream<List<TableSeatDto>> get seats => seats_.stream;

  @override
  Future<CommandResultDto> seatAi(int seat) async {
    seatAiRequests.add(seat);
    return const Accepted();
  }

  final observers_ = StreamController<List<String>>.broadcast(sync: true);
  final clock_ = StreamController<TurnClockDto?>.broadcast(sync: true);
  var moreTimeAsks = 0;
  CommandResultDto moreTimeAnswer = const Accepted();

  @override
  Stream<TurnClockDto?> get turnClock => clock_.stream;

  @override
  Future<CommandResultDto> askMoreTime() async {
    moreTimeAsks++;
    return moreTimeAnswer;
  }

  final autopilotRequests = <bool>[];
  CommandResultDto autopilotAnswer = const Accepted();

  @override
  Future<CommandResultDto> setAutopilot({required bool on}) async {
    autopilotRequests.add(on);
    return autopilotAnswer;
  }

  @override
  Stream<List<String>> get observers => observers_.stream;

  @override
  void close() => closed = true;
}

PlayerViewDto _waitingOn(int seat) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: [
    for (var id = 1; id < 4; id++)
      SeatedPlayer(
        id: PlayerId(id),
        seat: RelativeSeat.left,
        isPassed: false,
        isDealer: false,
        isPicker: false,
        isGoingAlone: false,
        isToAct: id == seat,
      ),
  ],
  isMyTurnToAct: false,
  phase: const PickPhaseViewDto(),
);

class _FakeAdvisor implements IAdvisor {
  AdviceDto? advice;

  @override
  AdviceDto? advise(PlayerViewDto view) => advice;
}

void main() {
  late _FakeClient client;
  late _FakeAdvisor advisor;
  late TableController controller;

  setUp(() {
    client = _FakeClient();
    advisor = _FakeAdvisor();
    controller = TableController(client, advisor, timeScale: 0.001);
  });

  test('starts on the client\'s current view', () {
    expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
  });

  test('decision snapshots are shown as they arrive', () {
    client.show(const TrickPlayPhaseViewDto());
    expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
  });

  test('a settled hand is held until the player proceeds', () {
    // Given
    client.show(const HandResultPhaseViewDto(results: []));

    // When
    client.show(const PickPhaseViewDto());

    // Then
    expect(controller.view.phase, isA<HandResultPhaseViewDto>());
    expect(controller.isHolding, isTrue);
    controller.proceed();
    expect(controller.view.phase, isA<PickPhaseViewDto>());
  });

  test('a finished trick moves on by itself after a short pause', () async {
    // Given
    client.show(_trickResult);
    client.show(const TrickPlayPhaseViewDto());
    expect(controller.view.phase, isA<TrickResultPhaseViewDto>());

    // When
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Then
    expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
  });

  test('after the pause, what arrives next shows at once', () async {
    // Given
    client.show(_trickResult);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // When
    client.show(const TrickPlayPhaseViewDto());

    // Then
    expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
  });

  test('the other players\' moves are shown one at a time', () async {
    // Given
    final first = theirs(const TrickPlayPhaseViewDto(leadSuit: Suit.clubs));
    client.push(first);

    // When
    client.push(theirs(const TrickPlayPhaseViewDto(leadSuit: Suit.hearts)));

    // Then
    expect(controller.view, same(first));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(
      (controller.view.phase as TrickPlayPhaseViewDto).leadSuit,
      Suit.hearts,
    );
  });

  test('the time to see each played card is the player\'s choice', () async {
    // Given: test time runs a thousand times fast, so 30 s is 30 ms.
    controller.setCardSeconds(30);
    client.push(theirs(const TrickPlayPhaseViewDto(leadSuit: Suit.clubs)));

    // When
    client.push(theirs(const TrickPlayPhaseViewDto(leadSuit: Suit.hearts)));
    await Future<void>.delayed(const Duration(milliseconds: 10));

    // Then
    expect(
      (controller.view.phase as TrickPlayPhaseViewDto).leadSuit,
      Suit.clubs,
    );
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(
      (controller.view.phase as TrickPlayPhaseViewDto).leadSuit,
      Suit.hearts,
    );
  });

  test(
    'the time to look at a finished trick is set apart from card time',
    () async {
      // Given
      controller.setCardSeconds(0.5);
      controller.setTrickSeconds(30);

      // When
      client.show(_trickResult);
      client.show(const TrickPlayPhaseViewDto());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Then
      expect(controller.cardSeconds, 0.5);
      expect(controller.view.phase, isA<TrickResultPhaseViewDto>());
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
    },
  );

  test('the pace saved on this device is used at the next table', () {
    // When
    final paced = TableController(
      client,
      advisor,
      pace: _FakeStore('{"card":3,"trick":null}'),
    );

    // Then
    expect(paced.cardSeconds, 3);
    expect(paced.trickSeconds, isNull);
  });

  test('a change of pace is saved on this device', () {
    // Given
    final store = _FakeStore();
    final paced = TableController(client, advisor, pace: store);

    // When
    paced.setCardSeconds(2);
    paced.setTrickSeconds(8);

    // Then
    final saved = jsonDecode(store.saved!) as Map<String, Object?>;
    expect(saved['card'], 2);
    expect(saved['trick'], 8);
  });

  test('the time to watch a big moment is the player\'s choice, and kept', () {
    // Given
    final store = _FakeStore();
    TableController(client, advisor, pace: store).setEventSeconds(1.5);

    // When
    final next = TableController(client, advisor, pace: store);

    // Then
    expect(next.eventSeconds, 1.5);
  });

  test('every help setting the player switches on is kept for their next '
      'table', () {
    // Given
    client.view = PlayerViewDto(
      id: const PlayerId(0),
      hand: const [],
      opponents: const [],
      isMyTurnToAct: false,
      phase: const PickPhaseViewDto(),
      isCountingAidAllowed: true,
    );
    final store = _FakeStore();
    TableController(client, advisor, pace: store)
      ..toggleAutoHint()
      ..toggleCardGuide()
      ..toggleStealOffers()
      ..toggleCardTracker()
      ..toggleTrumpCount()
      ..toggleHandPoints();

    // When
    final next = TableController(client, advisor, pace: store);

    // Then
    expect(next.isAutoHint, isTrue);
    expect(next.isCardGuide, isTrue);
    expect(next.isStealOffered, isTrue);
    expect(next.showsCardTracker, isTrue);
    expect(next.showsTrumpCount, isTrue);
    expect(next.showsHandPoints, isTrue);
  });

  test('a setting switched back off stays off', () {
    // Given
    final store = _FakeStore();
    TableController(client, advisor, pace: store)
      ..toggleCardGuide()
      ..toggleCardGuide();

    // Then
    expect(TableController(client, advisor, pace: store).isCardGuide, isFalse);
  });

  test('a new deal holds the table while it is dealt, even when others act '
      'first', () async {
    // Given: a new hand, and the player to the left picks at once.
    PlayerViewDto dealt(PhaseViewDto phase) => PlayerViewDto(
      id: const PlayerId(0),
      hand: const [Card(Suit.hearts, Rank.nine)],
      opponents: const [],
      isMyTurnToAct: false,
      phase: phase,
    );
    client.push(dealt(const PickPhaseViewDto()));

    // When
    client.push(dealt(const BuryPhaseViewDto(isChopAllowed: true)));

    // Then: test time runs a thousand times fast.
    expect(controller.view.phase, isA<PickPhaseViewDto>());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.view.phase, isA<BuryPhaseViewDto>());
  });

  test(
    'a big moment is noted, and the table waits while it is shown',
    () async {
      // Given
      SeatedPlayer left({required bool picked}) => SeatedPlayer(
        id: const PlayerId(1),
        seat: RelativeSeat.left,
        isPassed: false,
        isDealer: false,
        isPicker: picked,
        isGoingAlone: false,
      );
      PlayerViewDto at(PhaseViewDto phase, {required bool picked}) =>
          PlayerViewDto(
            id: const PlayerId(0),
            hand: const [],
            opponents: [left(picked: picked)],
            isMyTurnToAct: false,
            phase: phase,
          );
      // A slower clock than the other tests: the hold must outlast a busy
      // test machine's pauses.
      final paced = TableController(client, advisor, timeScale: 0.02);
      client.push(at(const PickPhaseViewDto(), picked: false));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      // When: the player on the left picks, and buries at once.
      client.push(
        at(const BuryPhaseViewDto(isChopAllowed: true), picked: true),
      );
      client.push(at(const TrickPlayPhaseViewDto(), picked: true));

      // Then
      expect(paced.lastEvent!.kind, TableEventKind.picked);
      expect(paced.eventNumber, 1);
      expect(paced.view.phase, isA<BuryPhaseViewDto>());
      expect(paced.isCaughtUp, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(paced.view.phase, isA<TrickPlayPhaseViewDto>());
      expect(paced.isCaughtUp, isTrue);
    },
  );

  test('the player\'s own move made during an animation waits for it to '
      'finish, then goes', () async {
    // Given: a new deal long enough (170 ms) to act within even on a busy
    // machine, and this player picks first.
    controller = TableController(client, advisor, timeScale: 0.1);
    client.push(
      PlayerViewDto(
        id: const PlayerId(0),
        hand: const [Card(Suit.clubs, Rank.queen)],
        opponents: const [],
        isMyTurnToAct: true,
        phase: const PickPhaseViewDto(),
      ),
    );

    // When: they pick while the cards are still being dealt.
    final picking = controller.act(const PickCommandDto(PlayerId(0)));

    // Then
    expect(client.submitted, isEmpty);
    await picking;
    expect(client.submitted.single, isA<PickCommandDto>());
  });

  test('a big moment holds the table even when this player acts next', () {
    // Given
    SeatedPlayer left({required bool picked}) => SeatedPlayer(
      id: const PlayerId(1),
      seat: RelativeSeat.left,
      isPassed: false,
      isDealer: false,
      isPicker: picked,
      isGoingAlone: false,
    );
    PlayerViewDto at({required bool picked, required bool mine}) =>
        PlayerViewDto(
          id: const PlayerId(0),
          hand: const [],
          opponents: [left(picked: picked)],
          isMyTurnToAct: mine,
          phase: const TrickPlayPhaseViewDto(),
        );
    client.push(at(picked: false, mine: true));

    // When: the left player picks, and the next frame is this player's.
    client.push(at(picked: true, mine: true));
    client.push(at(picked: true, mine: false));

    // Then
    expect(controller.view.isMyTurnToAct, isTrue);
  });

  test('moving on from a settled hand shows the next deal, and holds it, '
      'rather than skipping past it', () async {
    // Given: the hand is settled; behind it, the next deal and a computer
    // player picking and chopping at once.
    PlayerViewDto next(PhaseViewDto phase, {bool picked = false}) =>
        PlayerViewDto(
          id: const PlayerId(0),
          hand: const [Card(Suit.hearts, Rank.nine)],
          opponents: [
            SeatedPlayer(
              id: const PlayerId(1),
              seat: RelativeSeat.left,
              isPassed: false,
              isDealer: false,
              isPicker: picked,
              isGoingAlone: picked,
            ),
          ],
          isMyTurnToAct: false,
          phase: phase,
        );
    client.show(const HandResultPhaseViewDto(results: []));
    client.push(next(const PickPhaseViewDto()));
    client.push(
      next(const BuryPhaseViewDto(isChopAllowed: true), picked: true),
    );
    client.push(next(const TrickPlayPhaseViewDto(), picked: true));

    // When
    controller.proceed();

    // Then
    expect(controller.view.phase, isA<PickPhaseViewDto>());
    expect(controller.isHolding, isTrue);
  });

  test('other players\' picks and passes are not held back', () async {
    // Given: the deal has been shown.
    client.push(theirs(const PickPhaseViewDto()));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    client.push(theirs(const PickPhaseViewDto()));

    // When
    client.push(theirs(const BuryPhaseViewDto(isChopAllowed: true)));

    // Then
    expect(controller.view.phase, isA<BuryPhaseViewDto>());
  });

  test('moving on before the next deal arrives shows it as it comes', () {
    // Given
    client.show(const HandResultPhaseViewDto(results: []));
    controller.proceed();

    // When
    client.show(const PickPhaseViewDto());

    // Then
    expect(controller.view.phase, isA<PickPhaseViewDto>());
  });

  test('a passed-out deal moves on by itself too', () async {
    // Given
    client.show(const AllPassPhaseViewDto());
    client.show(const PickPhaseViewDto());

    // When
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Then
    expect(controller.view.phase, isA<PickPhaseViewDto>());
  });

  test('a player may choose to pause after each trick', () async {
    // Given
    controller.setTrickSeconds(null);

    // When
    client.show(_trickResult);
    client.show(const TrickPlayPhaseViewDto());
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Then
    expect(controller.isPausedAfterTrick, isTrue);
    expect(controller.view.phase, isA<TrickResultPhaseViewDto>());
  });

  test('the steal is declined for the player unless they ask to be offered '
      'it', () {
    // When
    client.show(const StealPhaseViewDto());

    // Then
    expect(client.submitted.single, isA<DeclineStealCommandDto>());
  });

  test('a player who asks to be offered the steal decides it', () {
    // Given
    controller.toggleStealOffers();

    // When
    client.show(const StealPhaseViewDto());

    // Then
    expect(controller.isStealOffered, isTrue);
    expect(client.submitted, isEmpty);
  });

  test('in a review the steal is always the reviewer\'s to decide', () {
    // Given
    final own = _FakeClient();
    final review = TableController(own, advisor, isReview: true);
    addTearDown(review.dispose);

    // When
    own.show(const StealPhaseViewDto());

    // Then
    expect(own.submitted, isEmpty);
  });

  test('a review has no helps that would give away the AI\'s choice', () {
    // When
    final review = TableController(client, advisor, isReview: true);
    addTearDown(review.dispose);

    // Then
    expect(review.areHelpsAllowed, isFalse);
  });

  test('a Leaster result is held until the player proceeds', () {
    client.show(const LeasterResultPhaseViewDto(results: [], blind: []));
    client.show(const PickPhaseViewDto());

    expect(controller.view.phase, isA<LeasterResultPhaseViewDto>());
    controller.proceed();
    expect(controller.view.phase, isA<PickPhaseViewDto>());
  });

  test('proceeding stops at the next buffered result frame', () {
    client.show(_trickResult);
    client.show(const HandResultPhaseViewDto(results: []));
    client.show(const PickPhaseViewDto());

    controller.proceed();
    expect(controller.view.phase, isA<HandResultPhaseViewDto>());
    controller.proceed();
    expect(controller.view.phase, isA<PickPhaseViewDto>());
  });

  group('feedback', () {
    late _FakeSender sender;
    late TableController reporting;

    setUp(() {
      sender = _FakeSender();
      reporting = TableController(
        client,
        advisor,
        tableCode: 'ABCD',
        feedback: sender,
      );
    });

    test('a report says what the player said', () async {
      // When
      final id = await reporting.sendFeedback(
        tags: ['computer played oddly'],
        comment: 'Why that card?',
      );

      // Then
      expect(id, 'r1');
      expect(sender.sent.single['tags'], ['computer played oddly']);
      expect(sender.sent.single['comment'], 'Why that card?');
    });

    test('a report carries the game as the player saw it, and how they '
        'had it set up', () async {
      // Given
      client.show(const TrickPlayPhaseViewDto(leadSuit: Suit.clubs));
      reporting.setCardSeconds(3);

      // When
      await reporting.sendFeedback(tags: const [], comment: '');

      // Then
      final state = sender.sent.single['state']! as Map<String, Object?>;
      expect((state['view']! as Map)['phase'], isNotNull);
      expect(state['recent'], hasLength(2));
      expect(state['tableCode'], 'ABCD');
      expect((state['settings']! as Map)['cardSeconds'], 3);
      expect(state['appVersion'], isA<String>());
    });

    test('only the latest moves are kept for a report', () async {
      // Given
      for (var i = 0; i < 100; i++) {
        client.show(const PickPhaseViewDto());
      }

      // When
      await reporting.sendFeedback(tags: const [], comment: '');

      // Then
      final state = sender.sent.single['state']! as Map<String, Object?>;
      expect(state['recent'], hasLength(60));
    });
  });

  group('trick piles', () {
    const taken = TakenTrickDto(plays: [], winnerId: PlayerId(2), points: 17);

    test('a player who takes a trick has a pile with its points', () {
      // When
      client.show(const TrickPlayPhaseViewDto(history: [taken]));

      // Then
      expect(controller.pilePoints, {const PlayerId(2): 17});
    });

    test('the piles stay while a finished trick is shown', () {
      // Given
      client.show(const TrickPlayPhaseViewDto(history: [taken]));

      // When
      client.show(_trickResult);

      // Then
      expect(controller.pilePoints, {const PlayerId(2): 17});
    });

    test('a new deal clears the piles', () async {
      // Given
      client.show(const TrickPlayPhaseViewDto(history: [taken]));
      client.show(const HandResultPhaseViewDto(results: []));

      // When
      client.show(const PickPhaseViewDto());
      controller.proceed();

      // Then
      expect(controller.pilePoints, isEmpty);
    });
  });

  test('a refusal is shown, and cleared by the next action', () async {
    client.answer = const Rejected('Must follow suit');
    await controller.act(const PassCommandDto(PlayerId(0)));
    expect(controller.message, 'Must follow suit');

    client.answer = const Accepted();
    await controller.act(const PassCommandDto(PlayerId(0)));
    expect(controller.message, isNull);
  });

  test('a hint shows the advice and its reasons', () {
    advisor.advice = const AdviceDto(
      command: PassCommandDto(PlayerId(0)),
      summary: 'Pass',
      reasons: ['Too weak.'],
    );
    controller.hint();
    expect(controller.message, 'Hint: Pass. Too weak.');
  });

  test('cards chosen for the bury toggle, and clear when the bury is over', () {
    const qc = Card(Suit.clubs, Rank.queen);
    client.show(const BuryPhaseViewDto(isChopAllowed: true));
    controller.toggleBury(qc);
    expect(controller.burySelection, {qc});
    controller.toggleBury(qc);
    expect(controller.burySelection, isEmpty);

    controller.toggleBury(qc);
    client.show(const TrickPlayPhaseViewDto());
    expect(controller.burySelection, isEmpty);
  });

  test('connection problems are shown and cleared', () {
    client.status_.add('Connection lost — reconnecting…');
    expect(controller.connection, contains('reconnecting'));
    client.status_.add(null);
    expect(controller.connection, isNull);
  });

  test('an answer that arrives after the table is left is ignored', () async {
    // Given
    client.answer = const Rejected('Not your turn');
    final acting = controller.act(const PassCommandDto(PlayerId(0)));

    // When
    controller.dispose();

    // Then
    await expectLater(acting, completes);
  });

  test('disposing closes the client', () {
    controller.dispose();
    expect(client.closed, isTrue);
  });

  group('automatic hints', () {
    const advice = AdviceDto(
      command: PassCommandDto(PlayerId(0)),
      summary: 'Pass',
      reasons: ['Too weak to pick.'],
    );

    test('with automatic hints on, each decision shows its hint', () {
      // Given
      advisor.advice = advice;
      controller.toggleAutoHint();

      // When
      client.show(const TrickPlayPhaseViewDto());

      // Then
      expect(controller.message, 'Hint: Pass. Too weak to pick.');
    });

    test('with automatic hints off, no hint appears unasked', () {
      // Given
      advisor.advice = advice;

      // When
      client.show(const TrickPlayPhaseViewDto());

      // Then
      expect(controller.message, isNull);
    });

    test('turning automatic hints on during your turn hints at once', () {
      // Given
      advisor.advice = advice;

      // When
      controller.toggleAutoHint();

      // Then
      expect(controller.isAutoHint, isTrue);
      expect(controller.message, 'Hint: Pass. Too weak to pick.');
    });

    test('no hint is offered while it is someone else\'s turn', () {
      // Given
      advisor.advice = advice;
      controller.toggleAutoHint();
      controller.message = null;

      // When
      client.push(_waitingOn(1));

      // Then
      expect(controller.message, isNull);
    });
  });

  test('the card guide toggles on and off', () {
    // When
    controller.toggleCardGuide();

    // Then
    expect(controller.isCardGuide, isTrue);
  });

  group('new deals', () {
    PlayerViewDto dealt(List<Card> hand) => PlayerViewDto(
      id: const PlayerId(0),
      hand: hand,
      opponents: const [],
      isMyTurnToAct: false,
      phase: const PickPhaseViewDto(),
    );

    setUp(() {
      client.view = dealt(const []);
      controller = TableController(client, advisor, timeScale: 0.001);
    });

    test('the first hand counts as a deal', () {
      expect(controller.dealNumber, 1);
    });

    test('a new hand in the pick phase is a new deal', () async {
      // When: once the first deal has been shown.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      client.push(dealt(const [Card(Suit.hearts, Rank.nine)]));

      // Then
      expect(controller.dealNumber, 2);
    });

    test('another view of the same hand is not', () async {
      // Given
      await Future<void>.delayed(const Duration(milliseconds: 20));
      client.push(dealt(const [Card(Suit.hearts, Rank.nine)]));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // When
      client.push(dealt(const [Card(Suit.hearts, Rank.nine)]));

      // Then
      expect(controller.dealNumber, 2);
    });
  });

  group('counting aids', () {
    PlayerViewDto allowing(bool allowed) => PlayerViewDto(
      id: const PlayerId(0),
      hand: const [],
      opponents: const [],
      isMyTurnToAct: false,
      phase: const TrickPlayPhaseViewDto(),
      isCountingAidAllowed: allowed,
    );

    test('each aid is off until the player switches it on', () {
      // Given
      client.push(allowing(true));

      // When
      controller.toggleCardTracker();
      controller.toggleTrumpCount();
      controller.toggleHandPoints();

      // Then
      expect(controller.showsCardTracker, isTrue);
      expect(controller.showsTrumpCount, isTrue);
      expect(controller.showsHandPoints, isTrue);
    });

    test('a table that forbids counting aids shows none, whatever the '
        'player chose', () {
      // Given
      controller.toggleCardTracker();
      controller.toggleTrumpCount();

      // When
      client.push(allowing(false));

      // Then
      expect(controller.isCountingAidAllowed, isFalse);
      expect(controller.showsCardTracker, isFalse);
      expect(controller.showsTrumpCount, isFalse);
    });
  });

  group('turn timer', () {
    test('shows whose decision is being timed, and how long is left', () {
      // When
      client.clock_.add(
        const TurnClockDto(seat: 0, secondsLeft: 12, canExtend: true),
      );

      // Then
      expect(controller.turnClock!.seat, 0);
      expect(controller.secondsLeft, 12);
    });

    test('shows nothing once no decision is timed', () {
      // Given
      client.clock_.add(
        const TurnClockDto(seat: 0, secondsLeft: 12, canExtend: true),
      );

      // When
      client.clock_.add(null);

      // Then
      expect(controller.turnClock, isNull);
    });

    test('asking for more time asks the table', () async {
      // When
      await controller.askMoreTime();

      // Then
      expect(client.moreTimeAsks, 1);
    });

    test('a refused request for more time says why', () async {
      // Given
      client.moreTimeAnswer = const Rejected('No more time.');

      // When
      await controller.askMoreTime();

      // Then
      expect(controller.message, 'No more time.');
    });
  });

  group('stepping away', () {
    test(
      'the computer is asked to play for this player, and then to stop',
      () async {
        // When
        await controller.setAutopilot(on: true);

        // Then
        expect(client.autopilotRequests, [true]);
        expect(controller.isAutopilot, isTrue);

        // When
        await controller.setAutopilot(on: false);

        // Then
        expect(client.autopilotRequests, [true, false]);
        expect(controller.isAutopilot, isFalse);
      },
    );

    test('while away, results do not wait for Continue: the screen follows '
        'the game', () async {
      // Given
      await controller.setAutopilot(on: true);

      // When
      client.show(_trickResult);
      client.show(const TrickPlayPhaseViewDto());

      // Then
      expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
      expect(controller.isHolding, isFalse);
    });

    test('stepping away while a result is held jumps to the game as it '
        'stands', () async {
      // Given
      client.show(_trickResult);
      client.show(const TrickPlayPhaseViewDto());

      // When
      await controller.setAutopilot(on: true);

      // Then
      expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
    });

    test('a refusal leaves the player at the table, and says why', () async {
      // Given
      client.autopilotAnswer = const Rejected('No.');

      // When
      await controller.setAutopilot(on: true);

      // Then
      expect(controller.isAutopilot, isFalse);
      expect(controller.message, 'No.');
    });

    test('a player who stepped away is shown as away, and not waited for', () {
      // Given
      client.push(_waitingOn(2));

      // When
      client.seats_.add([
        const TableSeatDto(
          seat: 2,
          kind: TableSeatKind.human,
          name: 'Carol',
          isConnected: true,
          isAutopilot: true,
        ),
      ]);

      // Then
      expect(controller.nameOf(const PlayerId(2)), 'Carol (away)');
      expect(controller.waiting, isNull);
    });
  });

  group('observers', () {
    _FakeAdvisor advising() => _FakeAdvisor()
      ..advice = const AdviceDto(
        command: PassCommandDto(PlayerId(0)),
        summary: 'Pass',
        reasons: ['Weak hand.'],
      );

    test('everyone at the table is told who is observing', () {
      // Given
      final client = _FakeClient();
      final controller = TableController(client, advising());

      // When
      client.observers_.add(['Janice']);

      // Then
      expect(controller.observers, ['Janice']);
    });

    PlayerViewDto watched() => PlayerViewDto(
      id: const PlayerId(0),
      hand: const [],
      opponents: const [],
      isMyTurnToAct: false,
      phase: const PickPhaseViewDto(),
      revealed: const RevealedCardsDto(hands: [], blind: [], buried: []),
    );

    test('a client that joined to watch is observing', () {
      // When
      final controller = TableController(
        _FakeClient()..view = watched(),
        advising(),
        isObserving: true,
      );

      // Then
      expect(controller.isObserving, isTrue);
    });

    test(
      'a player at a face-up table sees every card but is not observing',
      () {
        // When
        final controller = TableController(
          _FakeClient()..view = watched(),
          advising(),
        );

        // Then
        expect(controller.isObserving, isFalse);
      },
    );

    test('an observer is offered no hints: nothing is theirs to decide', () {
      // Given
      final client = _FakeClient()..view = watched();
      final controller = TableController(client, advising(), isObserving: true);

      // When
      controller.hint();

      // Then
      expect(controller.message, isNot(contains('Hint')));
    });
  });

  group('player names', () {
    test('a seated player is called by their name', () {
      // Given
      client.seats_.add(const [
        TableSeatDto(
          seat: 2,
          kind: TableSeatKind.human,
          name: 'Bob',
          isConnected: true,
        ),
      ]);

      // Then
      expect(controller.nameOf(const PlayerId(2)), 'Bob');
    });

    test('a computer, an empty seat or an offline game uses the seat', () {
      // Given
      client.seats_.add(const [
        TableSeatDto(
          seat: 1,
          kind: TableSeatKind.ai,
          name: '',
          isConnected: true,
        ),
      ]);

      // Then
      expect(controller.nameOf(const PlayerId(1)), 'Player 1');
      expect(controller.nameOf(const PlayerId(3)), 'Player 3');
    });
  });

  group('waiting for others', () {
    test('an empty seat being waited on can be given to a computer', () {
      // Given
      client.view = _waitingOn(3);
      client.seats_.add(const [
        TableSeatDto(
          seat: 3,
          kind: TableSeatKind.open,
          name: '',
          isConnected: false,
        ),
      ]);

      // When
      final waiting = controller.waiting!;

      // Then
      expect(waiting.text, contains('nobody has joined'));
      expect(waiting.openSeat, 3);
    });

    test('a connected player is waited for, not replaced', () {
      // Given
      client.view = _waitingOn(2);
      client.seats_.add(const [
        TableSeatDto(
          seat: 2,
          kind: TableSeatKind.human,
          name: 'Bob',
          isConnected: true,
        ),
      ]);

      // When
      final waiting = controller.waiting!;

      // Then
      expect(waiting.text, 'Waiting for Bob (Player 2)…');
      expect(waiting.openSeat, isNull);
    });

    test('seating a computer asks the server', () async {
      await controller.seatComputer(3);

      expect(client.seatAiRequests, [3]);
    });
  });

  group('a table with helps off (the daily match)', () {
    const advice = AdviceDto(
      command: PassCommandDto(PlayerId(0)),
      summary: 'Pass',
      reasons: ['Too weak to pick.'],
    );
    late TableController daily;

    setUp(() {
      daily = TableController(
        client,
        advisor,
        timeScale: 0.001,
        areHelpsAllowed: false,
        pace: _FakeStore('{"autoHint":true,"cardGuide":true}'),
      );
      advisor.advice = advice;
    });

    test('a hint asked for is refused', () {
      // When
      daily.hint();

      // Then
      expect(daily.message, 'No hints in the daily match.');
    });

    test('automatic hints stay off, even when this player keeps them on', () {
      // When
      client.show(const TrickPlayPhaseViewDto());

      // Then
      expect(daily.message, isNull);
    });

    test('the card guide stays off, even when this player keeps it on', () {
      // Then
      expect(daily.showsCardGuide, isFalse);
    });

    test('the computer will not play for the player', () async {
      // When
      await daily.setAutopilot(on: true);

      // Then
      expect(daily.isAutopilot, isFalse);
    });

    test('elsewhere the card guide shows when this player keeps it on', () {
      // When
      final ordinary = TableController(
        client,
        advisor,
        timeScale: 0.001,
        pace: _FakeStore('{"cardGuide":true}'),
      );

      // Then
      expect(ordinary.showsCardGuide, isTrue);
    });
  });
}
