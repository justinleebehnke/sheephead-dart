import '../card.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';
import 'hand_simulator.interface.dart';

/// Points in the trick (C.12): add up a trick, then add up what the
/// picking side took and say whether it made 61.
class TrickPointsQuestionMaker implements IChoiceQuestionMaker {
  const TrickPointsQuestionMaker(
    this._simulator,
    this._trump,
    this._shuffler,
    this._deck,
  );

  final IHandSimulator _simulator;

  /// Every card; those never dealt are the bury.
  final List<Card> _deck;
  final ITrumpEvaluator _trump;
  final IShuffler _shuffler;

  @override
  List<ChoiceQuestion> make(int count) => [
    for (var i = 0; i < count; i++) i.isEven ? _trickPoints() : _madeIt(),
  ];

  int _points(Iterable<Card> cards) =>
      cards.fold(0, (s, c) => s + _trump.cardPoints(c));

  ChoiceQuestion _trickPoints() {
    final trick = _simulator
        .play(players: 4, handSize: 6, tricks: 1)
        .tricks
        .single;
    final total = _points(trick.cards);
    final options = _shuffler.shuffle(
      {
        total,
        for (final d in _shuffler.shuffle([-11, -10, -4, -3, 2, 3, 4, 10, 11]))
          if (total + d >= 0) total + d,
      }.take(4).toList(),
    );
    return (
      rows: [(label: 'A finished trick', cards: trick.cards)],
      prompt: 'How many points are in this trick?',
      options: [for (final o in options) '$o'],
      answers: {options.indexOf(total)},
      why:
          '${trick.cards.map((c) => '${c.label} ${_trump.cardPoints(c)}').join(' + ')} '
          '= $total.',
    );
  }

  ChoiceQuestion _madeIt() {
    final hand = _simulator.play(players: 4, handSize: 6, tricks: 6);
    final picker = _shuffler.shuffle([0, 1, 2, 3]).first;
    final partner = (picker + 2) % 4;
    final played = hand.tricks.expand((t) => t.cards).toSet();
    final bury = [
      for (final c in _deck)
        if (!played.contains(c)) c,
    ];
    final won = [
      for (final t in hand.tricks)
        if (t.winner == picker || t.winner == partner) t.cards,
    ];
    final total = _points(bury) + _points(won.expand((t) => t));
    final isMade = total >= 61;
    return (
      rows: [
        (label: 'The bury', cards: bury),
        for (var i = 0; i < won.length; i++)
          (label: 'Trick taken ${i + 1}', cards: won[i]),
      ],
      prompt: 'The picking side took these (and buried two). Did it make it?',
      options: const ['Yes: 61 or more', 'No: 60 or less'],
      answers: {isMade ? 0 : 1},
      why:
          'They have $total points. The picking side needs 61 of the 120; '
          '60 is a loss.',
    );
  }
}
