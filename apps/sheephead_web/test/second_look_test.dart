import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/second_look.dart';
import 'package:sheephead_web/src/second_look.interface.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
import 'package:sheephead_web/src/table_controller.dart';
import 'package:sheephead_web/src/table_screen.dart';

const _me = PlayerId(0);
const _king = Card(Suit.clubs, Rank.king);
const _nine = Card(Suit.clubs, Rank.nine);
const _ace = Card(Suit.clubs, Rank.ace);
const _ten = Card(Suit.spades, Rank.ten);

PlayerViewDto _view({
  PhaseViewDto phase = const TrickPlayPhaseViewDto(
    leadSuit: null,
    trick: [],
    legalCards: [_king, _nine],
  ),
}) => PlayerViewDto(
  id: _me,
  hand: const [_king, _nine],
  opponents: [
    for (var i = 1; i <= 3; i++)
      SeatedPlayer(
        id: PlayerId(i),
        seat: RelativeSeat.values[i - 1],
        isPassed: false,
        isDealer: false,
        isPicker: i == 1,
        isGoingAlone: false,
      ),
  ],
  isMyTurnToAct: true,
  phase: phase,
);

class _Advises implements IAdvisor {
  const _Advises(this.command);
  final CommandDto? command;
  @override
  AdviceDto? advise(PlayerViewDto view) => switch (command) {
    null => null,
    final c => AdviceDto(command: c, summary: 'Do that', reasons: const []),
  };
}

/// The king and the nine are as good as each other.
class _KingIsNine implements IEqualCards {
  @override
  List<Card> equalTo(Card card, PlayerViewDto view) => [_king, _nine];
}

class _NoneEqual implements IEqualCards {
  @override
  List<Card> equalTo(Card card, PlayerViewDto view) => [card];
}

class _AlwaysStrays implements ISecondLook {
  @override
  bool strays(CommandDto move, PlayerViewDto view) => true;
}

class _NeverStrays implements ISecondLook {
  @override
  bool strays(CommandDto move, PlayerViewDto view) => false;
}

class _Store implements ISettingsStore {
  String? kept;
  @override
  String? load() => kept;
  @override
  void save(String json) => kept = json;
}

class _Client implements IGameClient {
  final submitted = <CommandDto>[];
  @override
  PlayerViewDto view = _view();
  @override
  Stream<PlayerViewDto> get views => const Stream.empty();
  @override
  Stream<String?> get status => const Stream.empty();
  @override
  Stream<List<TableSeatDto>> get seats => const Stream.empty();
  @override
  Stream<List<String>> get observers => const Stream.empty();
  @override
  Future<CommandResultDto> submit(CommandDto command) async {
    submitted.add(command);
    return const Accepted();
  }

  @override
  Future<CommandResultDto> seatAi(int seat) async => const Accepted();
  @override
  Future<CommandResultDto> setAutopilot({required bool on}) async =>
      const Accepted();
  @override
  Stream<TurnClockDto?> get turnClock => const Stream.empty();
  @override
  Future<CommandResultDto> askMoreTime() async => const Accepted();
  @override
  void close() {}
}

PlayCardCommandDto _play(Card card) =>
    PlayCardCommandDto(playerId: _me, card: card);

BuryCommandDto _bury(List<Card> cards, {bool chop = false}) =>
    BuryCommandDto(playerId: _me, cards: cards, chop: chop);

TableController _controller(
  _Client client, {
  ISecondLook? look,
  bool isOn = true,
  bool areHelpsAllowed = true,
  ISettingsStore? store,
}) {
  final controller = TableController(
    client,
    _Advises(_play(_nine)),
    timeScale: 0,
    secondLook: look ?? _AlwaysStrays(),
    areHelpsAllowed: areHelpsAllowed,
    pace: store,
  );
  if (isOn) controller.toggleSecondLook();
  return controller;
}

void main() {
  group('a move strays from the hint', () {
    bool strays(CommandDto move, CommandDto? hint, {IEqualCards? equals}) =>
        SecondLook(
          _Advises(hint),
          equals ?? _NoneEqual(),
        ).strays(move, _view());

    test('when it is another card, unless the two are equal', () {
      expect(strays(_play(_king), _play(_king)), isFalse);
      expect(strays(_play(_king), _play(_nine)), isTrue);
      expect(
        strays(_play(_king), _play(_nine), equals: _KingIsNine()),
        isFalse,
      );
    });

    test('when it buries other cards or chops otherwise, in any order', () {
      expect(strays(_bury([_ace, _ten]), _bury([_ten, _ace])), isFalse);
      expect(strays(_bury([_ace, _king]), _bury([_ten, _ace])), isTrue);
      expect(
        strays(_bury([_ace, _ten], chop: true), _bury([_ace, _ten])),
        isTrue,
      );
    });

    test(
      'when it picks where the hint passes, or steals where it declines',
      () {
        expect(
          strays(const PickCommandDto(_me), const PassCommandDto(_me)),
          isTrue,
        );
        expect(
          strays(const PassCommandDto(_me), const PassCommandDto(_me)),
          isFalse,
        );
        expect(
          strays(const StealCommandDto(_me), const DeclineStealCommandDto(_me)),
          isTrue,
        );
      },
    );

    test('never, when there is no hint', () {
      expect(strays(_play(_king), null), isFalse);
    });
  });

  group('asking for a second look', () {
    test('a straying move waits; it goes once the player is sure', () async {
      // Given
      final client = _Client();
      final controller = _controller(client);

      // When
      await controller.act(_play(_king));

      // Then
      expect(client.submitted, isEmpty);
      expect(controller.doubted, isNotNull);

      // When
      await controller.playDoubted();

      // Then
      expect((client.submitted.single as PlayCardCommandDto).card, _king);
      expect(controller.doubted, isNull);
    });

    test('thinking again drops the move', () async {
      final client = _Client();
      final controller = _controller(client);
      await controller.act(_play(_king));

      controller.thinkAgain();

      expect(controller.doubted, isNull);
      expect(client.submitted, isEmpty);
    });

    test('a move the hint agrees with goes straight through', () async {
      final client = _Client();
      await _controller(client, look: _NeverStrays()).act(_play(_nine));
      expect(client.submitted, hasLength(1));
    });

    test('nothing is asked unless switched on, or where no hints are '
        'allowed', () async {
      final off = _Client();
      await _controller(off, isOn: false).act(_play(_king));
      expect(off.submitted, hasLength(1));

      final ranked = _Client();
      await _controller(ranked, areHelpsAllowed: false).act(_play(_king));
      expect(ranked.submitted, hasLength(1));
    });

    test('the choice is kept for the next table', () {
      final store = _Store();
      _controller(_Client(), store: store);
      final next = _controller(_Client(), store: store, isOn: false);
      expect(next.isSecondLook, isTrue);
    });
  });

  for (final size in const [Size(320, 480), Size(390, 700)]) {
    testWidgets('at ${size.width.toInt()}×${size.height.toInt()}, the player '
        'is asked in place, without being told the hint', (tester) async {
      // Given
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = _Client();
      final controller = _controller(client);
      await tester.pumpWidget(
        MaterialApp(home: TableScreen(controller: controller)),
      );
      await tester.pump(const Duration(seconds: 3));

      // When
      await controller.act(_play(_king));
      await tester.pump();

      // Then
      expect(find.textContaining('Are you sure about the K♣?'), findsOneWidget);
      expect(find.textContaining('Do that'), findsNothing);
      expect(tester.takeException(), isNull);

      // When
      await tester.tap(find.text('Hint'));
      await tester.pump();

      // Then
      expect(find.textContaining('Do that'), findsOneWidget);
      expect(client.submitted, isEmpty);

      // When
      await tester.tap(find.text('Play it'));
      await tester.pump(const Duration(seconds: 1));

      // Then
      expect(client.submitted, hasLength(1));
    });
  }
}
