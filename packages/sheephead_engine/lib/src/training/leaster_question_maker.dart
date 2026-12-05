import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';
import 'hand_simulator.interface.dart';

/// Leaster (C.19): everyone passed and the hand was played anyway; the
/// fewest points wins, by default only among players who took a trick.
class LeasterQuestionMaker implements IChoiceQuestionMaker {
  const LeasterQuestionMaker(
    this._simulator,
    this._trump,
    this._isTricklessWinAllowed,
  );

  final IHandSimulator _simulator;
  final ITrumpEvaluator _trump;
  final bool _isTricklessWinAllowed;

  static const _names = ['You', 'Left', 'Across', 'Right'];
  static const _tie = 'Nobody: a tie';

  @override
  List<ChoiceQuestion> make(int count) => [
    for (var i = 0; i < count; i++) _ask(),
  ];

  ChoiceQuestion _ask() {
    final hand = _simulator.play(players: 4, handSize: 6, tricks: 6);
    final points = List.filled(4, 0);
    final tricks = List.filled(4, 0);
    for (final t in hand.tricks) {
      tricks[t.winner]++;
      points[t.winner] += t.cards.fold(0, (s, c) => s + _trump.cardPoints(c));
    }
    final eligible = [
      for (var s = 0; s < 4; s++)
        if (_isTricklessWinAllowed || tricks[s] > 0) s,
    ];
    final fewest = eligible
        .map((s) => points[s])
        .reduce((a, b) => a < b ? a : b);
    final lowest = [
      for (final s in eligible)
        if (points[s] == fewest) s,
    ];
    final right = lowest.length == 1 ? _names[lowest.single] : _tie;
    final options = [..._names, _tie];
    return (
      rows: const [],
      prompt:
          'Leaster: everyone passed. Who wins?\n'
          '${[for (var s = 0; s < 4; s++) '${_names[s]}: ${points[s]} points, ${tricks[s]} ${tricks[s] == 1 ? 'trick' : 'tricks'}'].join('\n')}',
      options: options,
      answers: {options.indexOf(right)},
      why: lowest.length == 1
          ? '$right has the fewest points'
                '${_isTricklessWinAllowed ? '' : ' of the players who took a trick'}'
                ', so $right wins and collects from everyone.'
          : 'Two players tie for the fewest points, so nobody is paid.',
    );
  }
}
