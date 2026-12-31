import '../ai/guide/bury_judge.interface.dart';
import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// "Which two would you bury?": a picker's eight cards (a hand worth
/// picking, plus the blind) and four pairs to choose from, judged by the
/// AI's bury score. Basic asks only hands where the best bury is clear;
/// close asks hands where another bury is nearly as good.
class BuryQuestionMaker implements IChoiceQuestionMaker {
  const BuryQuestionMaker(
    this._deck,
    this._partnerCard,
    this._counter,
    this._judge,
    this._trump,
    this._sorter,
    this._shuffler, {
    required this.isClose,
  });

  final List<Card> _deck;
  final Card _partnerCard;
  final IPickCounter _counter;
  final IBuryJudge _judge;
  final ITrumpEvaluator _trump;
  final IHandSorter _sorter;
  final IShuffler _shuffler;
  final bool isClose;

  /// How much better than every other bury a clear one is.
  static const _clear = 10;
  static const _maxDeals = 20000;

  @override
  List<ChoiceQuestion> make(int count) {
    final questions = <ChoiceQuestion>[];
    for (var deal = 0; deal < _maxDeals && questions.length < count; deal++) {
      final question = _ask(_shuffler.shuffle(_deck), deal % 4);
      if (question != null) questions.add(question);
    }
    return questions;
  }

  ChoiceQuestion? _ask(List<Card> cards, int seat) {
    final hand = _sorter.sort(cards.sublist(0, 8));
    if (hand.contains(_partnerCard)) return null;
    final dealt = cards.sublist(0, 6);
    final count = dealt.fold(0, (s, c) => s + _counter.value(c));
    if (count < _counter.need(seat, dealt)) return null;
    final scored = [
      for (var i = 0; i < 8; i++)
        for (var j = i + 1; j < 8; j++)
          (
            pair: [hand[i], hand[j]],
            score: _judge.score([hand[i], hand[j]], hand),
          ),
    ]..sort((a, b) => b.score.compareTo(a.score));
    final best = scored.first.score;
    final tops = scored.where((p) => p.score == best).toList();
    final near = scored
        .where((p) => p.score < best && p.score > best - _clear)
        .toList();
    final far = scored.where((p) => p.score <= best - _clear).toList();
    if (isClose ? near.isEmpty : near.isNotEmpty) return null;
    if (far.length < 3) return null;
    final distractors = [
      if (isClose) _shuffler.shuffle(near).first,
      ..._shuffler.shuffle(far).take(isClose ? 2 : 3),
    ];
    final options = _shuffler.shuffle([tops.first, ...distractors]);
    final answers = {
      for (var i = 0; i < options.length; i++)
        if (options[i].score == best) i,
    };
    return (
      rows: [(label: 'Your six cards and the blind', cards: hand)],
      prompt: 'Which two would you bury?',
      options: [
        for (final o in options) o.pair.map((c) => c.label).join(' + '),
      ],
      answers: answers,
      why: _why(tops.first.pair, hand),
    );
  }

  String _why(List<Card> buried, List<Card> hand) {
    final kept = [
      for (final c in hand)
        if (!buried.contains(c)) c,
    ];
    final points = buried.fold(0, (s, c) => s + _trump.cardPoints(c));
    final suits = {
      for (final c in kept)
        if (!_trump.isTrump(c)) c.suit,
    };
    final aces = [
      for (final c in kept)
        if (c.rank == Rank.ace && !_trump.isTrump(c)) c.label,
    ];
    return [
      '${isClose ? 'Our AI buries' : 'Bury'} '
          '${buried.map((c) => c.label).join(' and ')}: the bury counts for '
          'you, $points points banked.',
      if (buried.any(_trump.isTrump))
        'Every card left is trump, so a trump has to go.'
      else
        'Keep your trump: they win tricks.',
      if (!_judge.weakest(buried, hand).every(buried.contains))
        'Low trumps do nearly the same work, so bury the richest.',
      if (aces.isNotEmpty)
        'Keep the ${aces.join(' and ')}: an ace can win a trick of its own.',
      switch (suits.length) {
        0 => 'You keep nothing but trump.',
        1 => 'You keep only one fail suit, so you are hard to attack.',
        _ => 'You keep ${suits.length} fail suits.',
      },
    ].join(' ');
  }
}
