@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/table_events.dart';

SeatedPlayer _p({
  bool isPicker = false,
  bool isGoingAlone = false,
  bool isPartnerCardBuried = false,
  bool isPartner = false,
  bool isHoldingPartnerCard = false,
  bool isStealer = false,
  Card? card,
}) => SeatedPlayer(
  id: const PlayerId(1),
  seat: RelativeSeat.left,
  isPassed: false,
  isDealer: false,
  isPicker: isPicker,
  isGoingAlone: isGoingAlone,
  isPartnerCardBuried: isPartnerCardBuried,
  isPartner: isPartner,
  isHoldingPartnerCard: isHoldingPartnerCard,
  isStealer: isStealer,
  cardPlayed: card,
);

PlayerViewDto _v(
  SeatedPlayer left, {
  PhaseViewDto phase = const TrickPlayPhaseViewDto(),
  bool isIPicker = false,
}) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: [left],
  isMyTurnToAct: false,
  phase: phase,
  isIPicker: isIPicker,
);

void main() {
  test('nothing happened, nothing to show', () {
    expect(eventBetween(_v(_p()), _v(_p())), isNull);
  });

  test('a player picks', () {
    final e = eventBetween(_v(_p()), _v(_p(isPicker: true)))!;
    expect(e.kind, TableEventKind.picked);
    expect(e.who, const PlayerId(1));
  });

  test('the viewer picks', () {
    final e = eventBetween(_v(_p()), _v(_p(), isIPicker: true))!;
    expect(e.kind, TableEventKind.picked);
    expect(e.who, const PlayerId(0));
  });

  test('the picker chops', () {
    expect(
      eventBetween(
        _v(_p(isPicker: true)),
        _v(_p(isPicker: true, isGoingAlone: true)),
      )!.kind,
      TableEventKind.chopped,
    );
  });

  test('the picker buries the J♦, which is not a chop', () {
    expect(
      eventBetween(
        _v(_p(isPicker: true)),
        _v(_p(isPicker: true, isGoingAlone: true, isPartnerCardBuried: true)),
      )!.kind,
      TableEventKind.buriedJack,
    );
  });

  test('the partner is revealed', () {
    expect(
      eventBetween(_v(_p()), _v(_p(isPartner: true)))!.kind,
      TableEventKind.partnerRevealed,
    );
  });

  test('the picker is shown to have held the J♦', () {
    expect(
      eventBetween(
        _v(_p(isPicker: true)),
        _v(_p(isPicker: true, isHoldingPartnerCard: true)),
      )!.kind,
      TableEventKind.partnerRevealed,
    );
  });

  test('a player steals the blind', () {
    expect(
      eventBetween(_v(_p()), _v(_p(isStealer: true)))!.kind,
      TableEventKind.stole,
    );
  });

  test('a trick of more than 30 points is taken, with its points', () {
    // Given: A♠ (11) on the table from the left, and my 10♠ (10) and the
    // others' cards make 31.
    final before = _v(_p(card: const Card(Suit.spades, Rank.ace)));
    final after = _v(
      _p(card: const Card(Suit.spades, Rank.ace)),
      phase: const TrickResultPhaseViewDto(
        cardPlayed: Card(Suit.hearts, Rank.ace),
        trickWinnerId: PlayerId(1),
      ),
    );

    // When
    final e = eventBetween(before, after);

    // Then: 11 + 11 = 22 is not enough.
    expect(e, isNull);
  });

  test('a trick worth 31 is a big one', () {
    final after = PlayerViewDto(
      id: const PlayerId(0),
      hand: const [],
      opponents: [
        _p(card: const Card(Suit.spades, Rank.ace)),
        SeatedPlayer(
          id: const PlayerId(2),
          seat: RelativeSeat.across,
          isPassed: false,
          isDealer: false,
          isPicker: false,
          isGoingAlone: false,
          cardPlayed: const Card(Suit.clubs, Rank.queen),
        ),
      ],
      isMyTurnToAct: false,
      phase: const TrickResultPhaseViewDto(
        cardPlayed: Card(Suit.hearts, Rank.ace),
        trickWinnerId: PlayerId(2),
      ),
    );

    // 11 + 3 + 11 = 25: still short. Add a ten.
    expect(eventBetween(_v(_p()), after), isNull);
    final richer = PlayerViewDto(
      id: after.id,
      hand: const [],
      opponents: [
        ...after.opponents,
        SeatedPlayer(
          id: const PlayerId(3),
          seat: RelativeSeat.right,
          isPassed: false,
          isDealer: false,
          isPicker: false,
          isGoingAlone: false,
          cardPlayed: const Card(Suit.hearts, Rank.ten),
        ),
      ],
      isMyTurnToAct: false,
      phase: after.phase,
    );
    final e = eventBetween(_v(_p()), richer)!;
    expect(e.kind, TableEventKind.bigTrick);
    expect(e.who, const PlayerId(2));
    expect(e.points, 35);
  });
}
