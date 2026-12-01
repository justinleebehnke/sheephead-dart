import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

class _FixedReader implements ITableReader {
  _FixedReader(this.result);
  final TableReadDto result;

  @override
  TableReadDto read(PlayerViewDto view, TrickPlayPhaseViewDto phase) => result;
}

TableReadDto _read({
  required PlayRole role,
  String legal = 'JD JS 9H',
  bool revealed = false,
}) => TableReadDto(
  playerId: const PlayerId(0),
  hand: cards(legal),
  legalCards: cards(legal),
  trick: const [],
  isLeaster: false,
  role: role,
  isGoingAlone: false,
  isPartnerRevealed: revealed,
  friends: const [],
  playersAfter: const [],
  isPickerLast: false,
  outstandingTrump: const [],
  bossTrump: null,
  ledSuits: const [],
  pickerVoidSuits: const [],
  winning: null,
  trickPoints: 0,
  winningCards: cards(legal),
  isWinnerUnbeatable: false,
);

const _view = PlayerViewDto(
  id: PlayerId(0),
  hand: [],
  opponents: [],
  isMyTurnToAct: true,
  phase: TrickPlayPhaseViewDto(),
);

void main() {
  const partnerCard = Card(Suit.diamonds, Rank.jack);

  List<Card> legalFor(TableReadDto read) => HiddenPartnerCardReader(
    _FixedReader(read),
    partnerCard,
  ).read(_view, const TrickPlayPhaseViewDto()).legalCards;

  test(
    'the hidden partner does not play the J♦ while another card will do',
    () {
      expect(legalFor(_read(role: PlayRole.partner)), cards('JS 9H'));
    },
  );

  test('forced, the J♦ is played', () {
    expect(legalFor(_read(role: PlayRole.partner, legal: 'JD')), cards('JD'));
  });

  test('once the partner is known, nothing is hidden', () {
    expect(
      legalFor(_read(role: PlayRole.partner, revealed: true)),
      cards('JD JS 9H'),
    );
  });

  test('other roles are left alone', () {
    expect(legalFor(_read(role: PlayRole.defender)), cards('JD JS 9H'));
  });
}
