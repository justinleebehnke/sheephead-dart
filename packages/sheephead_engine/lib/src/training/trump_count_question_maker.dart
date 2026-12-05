import '../shuffler.interface.dart';
import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';
import 'hand_simulator.interface.dart';

/// Counting trump (C.13): how many trump you have not seen yet, and who has
/// shown out of trump (did not follow a trump lead with trump).
class TrumpCountQuestionMaker implements IChoiceQuestionMaker {
  const TrumpCountQuestionMaker(
    this._simulator,
    this._trump,
    this._trumpInDeck,
    this._shuffler,
  );

  final IHandSimulator _simulator;
  final ITrumpEvaluator _trump;
  final int _trumpInDeck;
  final IShuffler _shuffler;

  static const seatNames = ['You', 'Left', 'Across', 'Right'];
  static const _maxDeals = 5000;

  @override
  List<ChoiceQuestion> make(int count) {
    final questions = <ChoiceQuestion>[];
    for (var deal = 0; deal < _maxDeals && questions.length < count; deal++) {
      final hand = _simulator.play(
        players: 4,
        handSize: 6,
        tricks: 1 + deal % 4,
        leader: deal % 4,
      );
      final question = questions.length.isEven
          ? _unseen(hand)
          : _shownOut(hand);
      if (question != null) questions.add(question);
    }
    return questions;
  }

  List<CardRow> _rows(SimHand hand) => [
    for (var i = 0; i < hand.tricks.length; i++)
      (
        label: 'Trick ${i + 1}: ${seatNames[hand.tricks[i].leader]} led',
        cards: hand.tricks[i].cards,
      ),
    (label: 'Your hand', cards: hand.hands[0]),
  ];

  ChoiceQuestion _unseen(SimHand hand) {
    final played = hand.tricks.expand((t) => t.cards).where(_trump.isTrump);
    final mine = hand.hands[0].where(_trump.isTrump);
    final unseen = _trumpInDeck - played.length - mine.length;
    final options = _shuffler.shuffle(
      {
        unseen,
        for (final d in _shuffler.shuffle([-3, -2, -1, 1, 2, 3]))
          if (unseen + d >= 0) unseen + d,
      }.take(4).toList(),
    );
    return (
      rows: _rows(hand),
      prompt: 'How many trump have you not seen yet?',
      options: [for (final o in options) '$o'],
      answers: {options.indexOf(unseen)},
      why:
          'There are $_trumpInDeck trump. ${played.length} have been played '
          'and you hold ${mine.length}, so $unseen are somewhere else (some '
          'may be in the blind).',
    );
  }

  ChoiceQuestion? _shownOut(SimHand hand) {
    final out = <int>{};
    for (final t in hand.tricks) {
      if (!_trump.isTrump(t.cards.first)) continue;
      for (var i = 1; i < 4; i++) {
        final seat = (t.leader + i) % 4;
        if (seat != 0 && !_trump.isTrump(t.cards[i])) out.add(seat);
      }
    }
    if (out.isEmpty) return null;
    final target = _shuffler.shuffle(out.toList()).first;
    final others = [
      for (final s in [1, 2, 3])
        if (!out.contains(s)) s,
    ];
    final seats = _shuffler.shuffle([target, ...others]);
    return (
      rows: _rows(hand),
      prompt: 'Who has shown out of trump?',
      options: [for (final s in seats) seatNames[s]],
      answers: {seats.indexOf(target)},
      why:
          '${seatNames[target]} played a fail card on a trump lead, so '
          '${seatNames[target]} has no trump left. Remember it: every '
          'trump still out is with someone else.',
    );
  }
}
