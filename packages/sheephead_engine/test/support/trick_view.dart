import 'package:sheephead_engine/sheephead_engine.dart';

import 'cards.dart';

/// A view on lead or part-way through a trick. Seats are in playing order:
/// 0 is the viewer, 1 left, 2 across, 3 right; [ids] are their player ids.
/// Each of [history] was led by the viewer; [trick] was played by the seats
/// just before the viewer.
PlayerViewDto trickView({
  required String hand,
  String? legal,
  List<int> ids = const [0, 1, 2, 3],
  int picker = 1,
  int? stealer,
  bool isAlone = false,
  bool isLeaster = false,
  bool isDoubles = false,
  String bury = '',
  List<String> history = const [],
  String trick = '',
}) {
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  final onTable = cards(trick);
  return PlayerViewDto(
    id: PlayerId(ids[0]),
    hand: cards(hand),
    isMyTurnToAct: true,
    isLeaster: isLeaster,
    isDoublesHand: isDoubles,
    isIPicker: picker == 0 && !isLeaster,
    isIGoingAlone: picker == 0 && isAlone,
    isIStealer: stealer == 0,
    myBury: cards(bury),
    opponents: [
      for (var seat = 1; seat < 4; seat++)
        SeatedPlayer(
          id: PlayerId(ids[seat]),
          seat: RelativeSeat.values[seat - 1],
          isPassed: false,
          isDealer: false,
          isPicker: picker == seat && !isLeaster,
          isGoingAlone: picker == seat && isAlone,
          isStealer: stealer == seat,
        ),
    ],
    phase: TrickPlayPhaseViewDto(
      legalCards: cards(legal ?? hand),
      trick: [
        for (final (i, c) in onTable.indexed)
          PlayedCardDto(
            playerId: PlayerId(ids[4 - onTable.length + i]),
            card: c,
          ),
      ],
      history: [
        for (final t in history)
          TakenTrickDto(
            plays: [
              for (final (i, c) in cards(t).indexed)
                PlayedCardDto(playerId: PlayerId(ids[i]), card: c),
            ],
            winnerId: PlayerId(
              ids[const TrickResolver(trump).winner([
                for (final (i, c) in cards(t).indexed)
                  TrickPlay(playerIndex: i, card: c),
              ])],
            ),
            points: cards(t).fold(0, (s, c) => s + trump.cardPoints(c)),
          ),
      ],
    ),
  );
}

/// What the viewer of [view] knows, read by the real reader.
HandSoFarDto soFar(PlayerViewDto view) {
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  return HandSoFarReader(
    GameConfig.spitzer4(),
    const CardValues(trump, TrickResolver(trump)),
  ).read(view)!;
}
