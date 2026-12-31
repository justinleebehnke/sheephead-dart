import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_guide.dart';

/// What happened at one step of a reviewed hand, in words.
class HandStepText {
  const HandStepText(this._me, this._nameOf);

  final PlayerId _me;
  final String Function(PlayerId) _nameOf;

  String name(PlayerId id) => id == _me ? 'You' : _nameOf(id);

  String describe(HandReviewStepDto step) {
    final winner = step.trickWinnerId;
    return [
      if (step.move case final move?)
        _move(move)
      else if (winner != null)
        'The game played this trick by itself.'
      else if (step.trickNumber == 0 && step.dealerId != null)
        '${name(step.dealerId!)} dealt.'
      else
        'The hand is over.',
      if (winner != null)
        '${name(winner)} took trick ${step.trickNumber}: '
            '${step.trick.fold(0, (sum, p) => sum + cardPoints(p.card))} '
            'points.',
    ].join(' ');
  }

  /// Who made [step]'s move; null when nobody did.
  PlayerId? mover(HandReviewStepDto step) => switch (step.move) {
    PassCommandDto(:final playerId) ||
    PickCommandDto(:final playerId) ||
    BuryCommandDto(:final playerId) ||
    StealCommandDto(:final playerId) ||
    DeclineStealCommandDto(:final playerId) ||
    PlayCardCommandDto(:final playerId) => playerId,
    null => null,
  };

  /// The AI's reasons speak to whoever moved: when that isn't the reader,
  /// say who "you" is.
  String adviceTo(HandReviewStepDto step) {
    final id = mover(step);
    return id == null || id == _me ? '' : 'To ${_nameOf(id)}: ';
  }

  String _move(CommandDto move) => switch (move) {
    PassCommandDto(:final playerId) => '${name(playerId)} passed.',
    PickCommandDto(:final playerId) => '${name(playerId)} picked.',
    BuryCommandDto(:final playerId, :final cards, :final chop) =>
      '${name(playerId)} buried the '
          '${cards.map((c) => c.label).join(' and the ')}'
          '${chop ? ', going alone' : ''}.',
    StealCommandDto(:final playerId) => '${name(playerId)} stole the blind.',
    DeclineStealCommandDto(:final playerId) =>
      '${name(playerId)} didn\'t steal the blind.',
    PlayCardCommandDto(:final playerId, :final card) =>
      '${name(playerId)} played the ${card.label}.',
  };
}
