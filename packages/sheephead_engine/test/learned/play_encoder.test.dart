import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/ai/learned/play_encoder.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

class _FakePartners implements IPartnerReader {
  _FakePartners([this.estimates = const []]);
  final List<PartnerEstimateDto> estimates;

  @override
  List<PartnerEstimateDto> estimate(PlayerViewDto view) => estimates;
}

SeatedPlayer _seat(int id, RelativeSeat seat) => SeatedPlayer(
  id: PlayerId(id),
  seat: seat,
  isPassed: false,
  isDealer: false,
  isPicker: id == 2,
  isGoingAlone: false,
);

void main() {
  final config = GameConfig.spitzer4();
  final deck = config.deckComposition.cards;

  final view = PlayerViewDto(
    id: const PlayerId(0),
    hand: cards('QC 9H'),
    opponents: [
      _seat(1, RelativeSeat.left),
      _seat(2, RelativeSeat.across),
      _seat(3, RelativeSeat.right),
    ],
    isMyTurnToAct: true,
    phase: const PickPhaseViewDto(),
  );
  final phase = TrickPlayPhaseViewDto(
    trick: [PlayedCardDto(playerId: const PlayerId(1), card: card('AH'))],
    legalCards: cards('9H'),
  );
  TableReadDto read({int trickPoints = 11}) => TableReadDto(
    playerId: const PlayerId(0),
    hand: cards('QC 9H'),
    legalCards: cards('9H'),
    trick: phase.trick,
    isLeaster: false,
    role: PlayRole.defender,
    isGoingAlone: false,
    isPartnerRevealed: false,
    friends: const [],
    playersAfter: const [PlayerId(2), PlayerId(3)],
    isPickerLast: false,
    outstandingTrump: const [],
    bossTrump: null,
    ledSuits: const [Suit.hearts],
    pickerVoidSuits: const [],
    winning: phase.trick.single,
    trickPoints: trickPoints,
    winningCards: const [],
    isWinnerUnbeatable: false,
  );

  final encoder = PlayEncoder(config, _FakePartners());

  test('has the 280 features the network was trained on', () {
    expect(encoder.encode(view, phase, read()), hasLength(280));
  });

  test('marks each card in hand, and each legal card, in its deck slot', () {
    // When
    final f = encoder.encode(view, phase, read());

    // Then
    expect(f[deck.indexOf(card('QC'))], 1);
    expect(f[deck.indexOf(card('9H'))], 1);
    expect(f[26 + deck.indexOf(card('9H'))], 1);
    expect(f[26 + deck.indexOf(card('QC'))], 0);
  });

  test('a card on the table is recorded under the seat that played it', () {
    // When
    final f = encoder.encode(view, phase, read());

    // Then: left is the first of the three seats after the viewer.
    expect(f[52 + deck.indexOf(card('AH'))], 1);
    expect(f[52 + 26 + deck.indexOf(card('AH'))], 0);
  });

  test('every feature is rounded to a step of 1/255, as in training', () {
    // When: 11 of 45 points is 0.2444..., not itself a step.
    final f = encoder.encode(view, phase, read());

    // Then
    for (final x in f) {
      expect((x * 255 - (x * 255).round()).abs(), lessThan(1e-9));
    }
  });

  test('partner odds are read as fractions, by seat', () {
    // Given
    final withOdds = PlayEncoder(
      config,
      _FakePartners(const [
        PartnerEstimateDto(playerId: PlayerId(3), percent: 51, evidence: []),
      ]),
    );

    // When
    final f = withOdds.encode(view, phase, read());

    // Then: 51% is 0.51, which rounds to the step 130/255.
    expect(f.where((x) => (x - 130 / 255).abs() < 1e-9), isNotEmpty);
  });

  test('knows each card\'s slot, for reading the scores back', () {
    expect(encoder.indexOf(card('AH')), deck.indexOf(card('AH')));
  });
}
