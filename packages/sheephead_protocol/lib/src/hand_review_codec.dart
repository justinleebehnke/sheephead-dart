import 'package:sheephead_engine/sheephead_engine.dart';

import 'hand_review_codec.interface.dart';
import 'protocol_codec.interface.dart';

class HandReviewCodec implements IHandReviewCodec {
  const HandReviewCodec(this._protocol);

  final IProtocolCodec _protocol;

  @override
  Map<String, Object?> encode(HandReviewDto review) => {
    'steps': [for (final step in review.steps) _encodeStep(step)],
  };

  Map<String, Object?> _encodeStep(HandReviewStepDto s) => {
    'hands': [
      for (final h in s.hands)
        {'id': h.playerId.value, 'cards': _encodeCards(h.cards)},
    ],
    'blind': _encodeCards(s.blind),
    'buried': _encodeCards(s.buried),
    'trick': [
      for (final p in s.trick)
        {'id': p.playerId.value, 'card': _protocol.encodeCard(p.card)},
    ],
    'trickNumber': s.trickNumber,
    'trickWinnerId': ?s.trickWinnerId?.value,
    'dealerId': ?s.dealerId?.value,
    'pickerId': ?s.pickerId?.value,
    'partnerId': ?s.partnerId?.value,
    'stealerId': ?s.stealerId?.value,
    'isGoingAlone': s.isGoingAlone,
    'move': ?_encodeMove(s.move),
    'aiChoice': ?_encodeMove(s.aiChoice),
    'isAsAi': s.isAsAi,
    'summary': s.summary,
    'reasons': s.reasons,
    'results': [
      for (final r in s.results)
        {
          'id': r.id.value,
          'handPoints': r.handPoints,
          'runningTotal': r.runningTotal,
        },
    ],
  };

  List<String> _encodeCards(List<Card> cards) => [
    for (final c in cards) _protocol.encodeCard(c),
  ];

  Map<String, Object?>? _encodeMove(CommandDto? move) => move == null
      ? null
      : {'seat': _actor(move).value, 'command': _protocol.encodeCommand(move)};

  PlayerId _actor(CommandDto move) => switch (move) {
    PassCommandDto(:final playerId) ||
    PickCommandDto(:final playerId) ||
    BuryCommandDto(:final playerId) ||
    StealCommandDto(:final playerId) ||
    DeclineStealCommandDto(:final playerId) ||
    PlayCardCommandDto(:final playerId) => playerId,
  };

  @override
  HandReviewDto? decode(Object? json) {
    try {
      final steps = (json! as Map)['steps'] as List;
      if (steps.isEmpty) return null;
      return HandReviewDto(
        steps: [for (final s in steps) _decodeStep(s as Map)],
      );
    } on Object {
      // Not a reviewed hand, or one this version can't read.
      return null;
    }
  }

  HandReviewStepDto _decodeStep(Map<Object?, Object?> s) => HandReviewStepDto(
    hands: [
      for (final h in (s['hands']! as List).cast<Map<Object?, Object?>>())
        RevealedHandDto(playerId: _player(h['id'])!, cards: _cards(h['cards'])),
    ],
    blind: _cards(s['blind']),
    buried: _cards(s['buried']),
    trick: [
      for (final p in (s['trick']! as List).cast<Map<Object?, Object?>>())
        PlayedCardDto(
          playerId: _player(p['id'])!,
          card: _protocol.decodeCard(p['card'])!,
        ),
    ],
    trickNumber: s['trickNumber']! as int,
    trickWinnerId: _player(s['trickWinnerId']),
    dealerId: _player(s['dealerId']),
    pickerId: _player(s['pickerId']),
    partnerId: _player(s['partnerId']),
    stealerId: _player(s['stealerId']),
    isGoingAlone: s['isGoingAlone']! as bool,
    move: _decodeMove(s['move']),
    aiChoice: _decodeMove(s['aiChoice']),
    isAsAi: s['isAsAi']! as bool,
    summary: s['summary']! as String,
    reasons: [...(s['reasons']! as List).cast<String>()],
    results: [
      for (final r in (s['results']! as List).cast<Map<Object?, Object?>>())
        PlayerScore(
          id: _player(r['id'])!,
          handPoints: r['handPoints']! as int,
          runningTotal: r['runningTotal']! as int,
        ),
    ],
  );

  PlayerId? _player(Object? id) => id == null ? null : PlayerId(id as int);

  List<Card> _cards(Object? json) => [
    for (final c in json! as List) _protocol.decodeCard(c)!,
  ];

  CommandDto? _decodeMove(Object? json) {
    if (json == null) return null;
    final move = json as Map;
    return _protocol.decodeCommand(
      move['command'],
      PlayerId(move['seat'] as int),
    )!;
  }
}
