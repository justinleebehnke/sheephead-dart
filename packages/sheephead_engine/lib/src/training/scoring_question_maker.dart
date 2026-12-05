import '../hand_settlement.interface.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// The scoring lessons (C.20), in points, graded by the game's own
/// settlement.
enum ScoringStage {
  /// Card points to what each defender pays.
  perDefender,

  /// 2 vs 2: what each player gets.
  twoVsTwo,

  /// Going alone.
  alone,

  /// A doubles hand.
  doubles,

  /// A picker who took no trick.
  noTrick,
}

class ScoringQuestionMaker implements IChoiceQuestionMaker {
  const ScoringQuestionMaker(this._settlement, this._stage, this._shuffler);

  final IHandSettlement _settlement;
  final ScoringStage _stage;
  final IShuffler _shuffler;

  static const _points = [
    0, 18, 25, 30, 31, 45, 58, 60, 61, 64, 74, 88, 90, 91, 99, 105, 120, //
  ];

  @override
  List<ChoiceQuestion> make(int count) => [
    for (var i = 0; i < count; i++) _ask(),
  ];

  ChoiceQuestion _ask() {
    final input = _input();
    final s = _settlement.settle(input);
    final result =
        'The picking side took ${input.sidePoints} points and '
        '${input.sideTricks == 6
            ? 'every trick'
            : input.sideTricks == 0
            ? 'no trick'
            : '${input.sideTricks} of 6 tricks'}.'
        '${input.hasPartner ? '' : ' The picker went alone.'}'
        '${input.isDoubles ? ' It is a doubles hand.' : ''}'
        '${input.declarerTricks == 0 && input.sideTricks > 0 ? ' The picker personally took no trick.' : ''}';
    if (_stage == ScoringStage.perDefender) {
      const amounts = [3, 2, 1, -2, -4, -6];
      final options = [for (final a in amounts) _signed(a)];
      return (
        rows: const [],
        prompt:
            '$result\nWhat does each defender pay the picking side? '
            '(− means the defender receives.)',
        options: options,
        answers: {amounts.indexOf(s.perDefender)},
        why: _table(s.perDefender),
      );
    }
    final right = _line(s);
    final wrong = <String>{
      for (final w in _wrongs(input)) _line(_settlement.settle(w)),
    }..remove(right);
    final options = _shuffler.shuffle([
      right,
      ..._shuffler.shuffle(wrong.toList()).take(3),
    ]);
    return (
      rows: const [],
      prompt: '$result\nWhat does each player get?',
      options: options,
      answers: {options.indexOf(right)},
      why: '${_table(s.perDefender)} ${_explain(input)}',
    );
  }

  SettlementInput _input() {
    final points = _shuffler.shuffle(_points).first;
    final tricks = switch (points) {
      0 => 0,
      120 => 6,
      // About one trick per 22 points, as real hands go.
      _ => (points ~/ 22 + _shuffler.shuffle([0, 1]).first).clamp(1, 5),
    };
    return (
      sidePoints: points,
      sideTricks: tricks,
      allTricks: 6,
      declarerTricks: _stage == ScoringStage.noTrick ? 0 : tricks,
      hasPartner: _stage != ScoringStage.alone,
      isDoubles: _stage == ScoringStage.doubles,
    );
  }

  /// The same hand scored with a rule forgotten, for wrong options.
  List<SettlementInput> _wrongs(SettlementInput i) => [
    (
      sidePoints: i.sidePoints,
      sideTricks: i.sideTricks,
      allTricks: 6,
      declarerTricks: i.declarerTricks,
      hasPartner: !i.hasPartner,
      isDoubles: i.isDoubles,
    ),
    (
      sidePoints: i.sidePoints,
      sideTricks: i.sideTricks,
      allTricks: 6,
      declarerTricks: i.declarerTricks,
      hasPartner: i.hasPartner,
      isDoubles: !i.isDoubles,
    ),
    (
      sidePoints: i.sidePoints,
      sideTricks: i.sideTricks,
      allTricks: 6,
      declarerTricks: i.declarerTricks == 0 ? 1 : 0,
      hasPartner: i.hasPartner,
      isDoubles: i.isDoubles,
    ),
    (
      sidePoints: i.sidePoints > 60 ? 45 : 74,
      sideTricks: i.sideTricks.clamp(1, 5),
      allTricks: 6,
      declarerTricks: i.declarerTricks.clamp(0, 5),
      hasPartner: i.hasPartner,
      isDoubles: i.isDoubles,
    ),
  ];

  String _line(Settlement s) => [
    'Picker ${_signed(s.declarer)}',
    if (s.partner case final p?) 'Partner ${_signed(p)}',
    'Defenders ${_signed(s.defender)} each',
  ].join(' · ');

  String _table(int perDefender) =>
      'Each defender pays ${_signed(perDefender)}. The table: every trick '
      '+3, 91+ +2, 61–90 +1, 31–60 −2, 30 or less −4, no trick −6.';

  String _explain(SettlementInput i) => [
    if (!i.hasPartner) 'Alone: three times as much, from each defender.',
    if (i.isDoubles) 'Doubles: twice as much.',
    if (i.declarerTricks == 0)
      'No trick for the picker: they pay 4 to every other player, never '
          'doubled.',
    'The scores always add up to zero.',
  ].join(' ');

  static String _signed(int n) => n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');
}
