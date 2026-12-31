import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

const _me = PlayerId(0);
const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

PlayedCardDto _p(PlayerId id, String c) =>
    PlayedCardDto(playerId: id, card: card(c));

void main() {
  test('the rules AI, as a picker with no trick, takes a sure one from its '
      'partner rather than schmear', () {
    // Given: the right player played the J♦, so is the partner, and is
    // winning; the picker plays last and has taken no trick.
    final view = PlayerViewDto(
      id: _me,
      hand: cards('AH JH KD 9D 9H'),
      isMyTurnToAct: true,
      isIPicker: true,
      opponents: [
        for (final (id, seat) in [
          (_left, RelativeSeat.left),
          (_across, RelativeSeat.across),
          (_right, RelativeSeat.right),
        ])
          SeatedPlayer(
            id: id,
            seat: seat,
            isPassed: false,
            isDealer: false,
            isPicker: false,
            isGoingAlone: false,
            isPartner: id == _right,
          ),
      ],
      phase: TrickPlayPhaseViewDto(
        trick: [_p(_left, 'AC'), _p(_across, '9C'), _p(_right, 'JD')],
        history: [
          TakenTrickDto(
            plays: [
              _p(_across, 'AS'),
              _p(_right, 'KS'),
              _p(_me, '8D'),
              _p(_left, '10D'),
            ],
            winnerId: _left,
            points: 25,
          ),
        ],
        legalCards: cards('AH JH KD 9D 9H'),
      ),
    );

    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(view);

    // Then
    expect(advice!.command, isA<PlayCardCommandDto>());
    expect((advice.command as PlayCardCommandDto).card, card('JH'));
  });

  test('the rules AI, as a picker secretly holding the J♦, leads another '
      'jack', () {
    // Given: the picker leads the first trick, the Q♣ still out.
    final view = PlayerViewDto(
      id: _me,
      hand: cards('JD JH 8D AS KH 9C'),
      isMyTurnToAct: true,
      isIPicker: true,
      opponents: [
        for (final (id, seat) in [
          (_left, RelativeSeat.left),
          (_across, RelativeSeat.across),
          (_right, RelativeSeat.right),
        ])
          SeatedPlayer(
            id: id,
            seat: seat,
            isPassed: false,
            isDealer: false,
            isPicker: false,
            isGoingAlone: false,
          ),
      ],
      phase: TrickPlayPhaseViewDto(
        trick: const [],
        legalCards: cards('JD JH 8D AS KH 9C'),
      ),
    );

    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(view);

    // Then
    expect((advice!.command as PlayCardCommandDto).card, card('JH'));
  });

  test('the rules AI, playing last to a trick it wins, banks the A♦', () {
    // Given: the picker (left) led the A♣; the viewer has no clubs.
    final view = PlayerViewDto(
      id: _me,
      hand: cards('9D AD QS JH 9H'),
      isMyTurnToAct: true,
      opponents: [
        for (final (id, seat) in [
          (_left, RelativeSeat.left),
          (_across, RelativeSeat.across),
          (_right, RelativeSeat.right),
        ])
          SeatedPlayer(
            id: id,
            seat: seat,
            isPassed: false,
            isDealer: false,
            isPicker: id == _left,
            isGoingAlone: false,
          ),
      ],
      phase: TrickPlayPhaseViewDto(
        trick: [_p(_left, 'AC'), _p(_across, '9C'), _p(_right, 'KC')],
        legalCards: cards('9D AD QS JH 9H'),
      ),
    );

    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(view);

    // Then
    expect((advice!.command as PlayCardCommandDto).card, card('AD'));
  });

  test('the rules AI, as a picker leading the top three trump, says any '
      'of them will do', () {
    // Given: the picker leads the first trick.
    final view = PlayerViewDto(
      id: _me,
      hand: cards('QC 7D QS AS KH 9C'),
      isMyTurnToAct: true,
      isIPicker: true,
      opponents: [
        for (final (id, seat) in [
          (_left, RelativeSeat.left),
          (_across, RelativeSeat.across),
          (_right, RelativeSeat.right),
        ])
          SeatedPlayer(
            id: id,
            seat: seat,
            isPassed: false,
            isDealer: false,
            isPicker: false,
            isGoingAlone: false,
          ),
      ],
      phase: TrickPlayPhaseViewDto(
        trick: const [],
        legalCards: cards('QC 7D QS AS KH 9C'),
      ),
    );

    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(view);

    // Then
    expect(advice!.summary, contains('the Q♣, the 7♦ or the Q♠'));
  });

  test('the rules AI, a defender second to an empty trick the picker is '
      'winning, plays second hand low', () {
    // Given: the picker (right) led the 9♦; the viewer holds the Q♠.
    final view = PlayerViewDto(
      id: _me,
      hand: cards('QS 8D AS KH 9C'),
      isMyTurnToAct: true,
      opponents: [
        for (final (id, seat) in [
          (_left, RelativeSeat.left),
          (_across, RelativeSeat.across),
          (_right, RelativeSeat.right),
        ])
          SeatedPlayer(
            id: id,
            seat: seat,
            isPassed: false,
            isDealer: false,
            isPicker: id == _right,
            isGoingAlone: false,
          ),
      ],
      phase: TrickPlayPhaseViewDto(
        trick: [_p(_right, '9D')],
        legalCards: cards('QS 8D'),
      ),
    );

    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(view);

    // Then
    expect((advice!.command as PlayCardCommandDto).card, card('8D'));
  });

  test('the rules AI, as the picker second to a rich trick, takes it with a '
      'queen rather than the A♦', () {
    // Given: the right (a defender) led the A♣; the picker has no clubs.
    final view = PlayerViewDto(
      id: _me,
      hand: cards('AD QH AS KH 9H 10S'),
      isMyTurnToAct: true,
      isIPicker: true,
      opponents: [
        for (final (id, seat) in [
          (_left, RelativeSeat.left),
          (_across, RelativeSeat.across),
          (_right, RelativeSeat.right),
        ])
          SeatedPlayer(
            id: id,
            seat: seat,
            isPassed: false,
            isDealer: false,
            isPicker: false,
            isGoingAlone: false,
          ),
      ],
      phase: TrickPlayPhaseViewDto(
        trick: [_p(_right, 'AC')],
        legalCards: cards('AD QH AS KH 9H 10S'),
      ),
    );

    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(view);

    // Then
    expect((advice!.command as PlayCardCommandDto).card, card('QH'));
  });

  test('the rules AI, a defender playing last to a trick a friend has for '
      'sure, keeps its Q♣ and gives the J♣', () {
    // Given: the picker (right) chopped and led the 9♦; the across player
    // threw the A♣ and the left player's 7♦ is winning.
    final view = PlayerViewDto(
      id: _me,
      hand: cards('QC JC 8D AH'),
      isMyTurnToAct: true,
      opponents: [
        for (final (id, seat) in [
          (_left, RelativeSeat.left),
          (_across, RelativeSeat.across),
          (_right, RelativeSeat.right),
        ])
          SeatedPlayer(
            id: id,
            seat: seat,
            isPassed: false,
            isDealer: false,
            isPicker: id == _right,
            isGoingAlone: id == _right,
          ),
      ],
      phase: TrickPlayPhaseViewDto(
        trick: [_p(_right, '9D'), _p(_across, 'AC'), _p(_left, '7D')],
        legalCards: cards('QC JC 8D'),
      ),
    );

    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(view);

    // Then
    expect((advice!.command as PlayCardCommandDto).card, card('JC'));
  });

  test('the rules AI, a defender last to a trick the picker lost, gives '
      'nothing to the likelier partner', () {
    // Given: across, 52% likely to be the partner against left's 18%, has it
    // with the A♣
    final view = trickView(
      hand: 'AS 9S KS 10S 9H KH',
      picker: 3,
      trick: '9C AC KC',
    );

    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(view);

    // Then
    expect((advice!.command as PlayCardCommandDto).card.rank, Rank.nine);
  });

  test('the rules AI, as a picker secretly holding the J♦, opens with a '
      'stronger jack', () {
    // When
    final advice = const AiFactory()
        .createAdvisor(GameConfig.spitzer4())
        .advise(trickView(hand: 'JD JS 8D AS KH 9C', picker: 0));

    // Then
    expect((advice!.command as PlayCardCommandDto).card, card('JS'));
  });
}
