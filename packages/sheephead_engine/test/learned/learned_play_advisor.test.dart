import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/ai/learned/learned_play_advisor.dart';
import 'package:sheephead_engine/src/ai/learned/network.interface.dart';
import 'package:sheephead_engine/src/ai/learned/play_encoder.interface.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

class _FakeReader implements ITableReader {
  @override
  TableReadDto read(PlayerViewDto view, TrickPlayPhaseViewDto phase) =>
      TableReadDto(
        playerId: view.id,
        hand: view.hand,
        legalCards: phase.legalCards,
        trick: phase.trick,
        isLeaster: false,
        role: PlayRole.defender,
        isGoingAlone: false,
        isPartnerRevealed: false,
        friends: const [],
        playersAfter: const [],
        isPickerLast: false,
        outstandingTrump: const [],
        bossTrump: null,
        ledSuits: const [],
        pickerVoidSuits: const [],
        winning: null,
        trickPoints: 0,
        winningCards: const [],
        isWinnerUnbeatable: false,
      );
}

/// Each card's slot is its position in [order].
class _FakeEncoder implements IPlayEncoder {
  _FakeEncoder(this.order);
  final List<Card> order;

  @override
  List<double> encode(
    PlayerViewDto view,
    TrickPlayPhaseViewDto phase,
    TableReadDto read,
  ) => const [];

  @override
  int indexOf(Card card) => order.indexOf(card);
}

class _FakeNetwork implements INetwork {
  _FakeNetwork(this.out);
  final List<double> out;

  @override
  List<double> scores(List<double> input) => out;
}

PlayerViewDto _view(PhaseViewDto phase, {bool myTurn = true}) => PlayerViewDto(
  id: const PlayerId(2),
  hand: cards('QC 9H AS'),
  opponents: const [],
  isMyTurnToAct: myTurn,
  phase: phase,
);

void main() {
  final order = cards('QC 9H AS');

  test('plays the legal card the network rates highest', () {
    // Given: Q♣ scores highest but must not be played.
    final advisor = LearnedPlayAdvisor(
      _FakeReader(),
      _FakeEncoder(order),
      _FakeNetwork(const [9, 2, 5]),
    );
    final phase = TrickPlayPhaseViewDto(legalCards: cards('9H AS'));

    // When
    final advice = advisor.advise(_view(phase))!;

    // Then
    final command = advice.command as PlayCardCommandDto;
    expect(command.card, card('AS'));
    expect(command.playerId, const PlayerId(2));
  });

  test('has nothing to say off its turn or outside card play', () {
    final advisor = LearnedPlayAdvisor(
      _FakeReader(),
      _FakeEncoder(order),
      _FakeNetwork(const [1, 2, 3]),
    );

    expect(
      advisor.advise(
        _view(TrickPlayPhaseViewDto(legalCards: cards('9H')), myTurn: false),
      ),
      isNull,
    );
    expect(advisor.advise(_view(const PickPhaseViewDto())), isNull);
  });
}
