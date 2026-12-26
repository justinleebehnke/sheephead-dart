import '../ai/guide/bury_judge.interface.dart';
import '../card.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';
import 'fast_rules.interface.dart';

/// Who is with you (C.8), read from the hand in front of you: with a secret
/// partner, secretly alone, or strong enough to chop; and, when someone
/// else picked, their partner or a defender.
class PartnerRulesQuestionMaker implements IChoiceQuestionMaker {
  const PartnerRulesQuestionMaker(
    this._deck,
    this._partnerCard,
    this._loneMultiplier,
    this._rules,
    this._judge,
    this._sorter,
    this._shuffler,
  );

  final List<Card> _deck;
  final Card _partnerCard;
  final int _loneMultiplier;
  final IFastRules _rules;
  final IBuryJudge _judge;
  final IHandSorter _sorter;
  final IShuffler _shuffler;

  static const _maxDeals = 50000;

  /// The fewest trumps a picker's kept hand shows, so it looks picked.
  static const _pickedTrumps = 3;

  @override
  List<ChoiceQuestion> make(int count) {
    final kinds = [_partner, _secretlyAlone, _chop, _isPartner, _isDefender];
    return _shuffler.shuffle([
      for (var i = 0; i < count; i++) ?kinds[i % kinds.length](),
    ]);
  }

  ChoiceQuestion? _partner() => _picked(
    (hand) =>
        !hand.contains(_partnerCard) &&
        _rules.trumpsToPick(hand) >= _pickedTrumps &&
        !_rules.isAlone(hand) &&
        _seats.every((s) => _judge.chopCount(hand) < _judge.chopNeed(s)),
    0,
    'You do not hold the ${_partnerCard.label}, so whoever does is your '
    'secret partner. To chop you would want nothing but trump, with the best '
    'one.',
  );

  ChoiceQuestion? _secretlyAlone() => _picked(
    (hand) =>
        hand.contains(_partnerCard) &&
        _rules.trumpsToPick(hand) >= _pickedTrumps,
    1,
    'You hold the ${_partnerCard.label} yourself, so there is no partner, '
    'and nobody else knows. You may not chop: there is no one to cut off.',
  );

  ChoiceQuestion? _chop() => _picked(
    (hand) =>
        !hand.contains(_partnerCard) &&
        _rules.isAlone(hand) &&
        _seats.every((s) => _judge.chopCount(hand) >= _judge.chopNeed(s)),
    2,
    'All six are trump, with the best one: chop. The '
    '${_partnerCard.label} holder becomes a defender, and the hand pays '
    '$_loneMultiplier times as much.',
  );

  ChoiceQuestion? _isPartner() => _other(
    isHeld: true,
    'You hold the ${_partnerCard.label}, so you are the picker\'s partner. '
    'Keep it secret; the table finds out when you play it.',
  );

  ChoiceQuestion? _isDefender() => _other(
    isHeld: false,
    'You do not hold the ${_partnerCard.label}, so you defend against the '
    'picker, with whoever else does not hold it.',
  );

  static const _seats = [0, 1, 2, 3];

  ChoiceQuestion? _picked(
    bool Function(List<Card>) fits,
    int answer,
    String why,
  ) => _ask(
    fits,
    prompt: 'You picked and keep these six. How do you play?',
    options: const [
      'With a secret partner',
      'Alone, and only I know it',
      'Chop: I go alone, and say so',
    ],
    answer: answer,
    why: why,
  );

  ChoiceQuestion? _other(String why, {required bool isHeld}) => _ask(
    (hand) => hand.contains(_partnerCard) == isHeld,
    prompt: 'Someone else picked. Who are you?',
    options: const ['The picker\'s partner', 'A defender'],
    answer: isHeld ? 0 : 1,
    why: why,
  );

  ChoiceQuestion? _ask(
    bool Function(List<Card>) fits, {
    required String prompt,
    required List<String> options,
    required int answer,
    required String why,
  }) {
    for (var deal = 0; deal < _maxDeals; deal++) {
      final hand = _shuffler.shuffle(_deck).sublist(0, 6);
      if (!fits(hand)) continue;
      return (
        rows: [(label: 'Your hand', cards: _sorter.sort(hand))],
        prompt: prompt,
        options: options,
        answers: {answer},
        why: why,
      );
    }
    return null;
  }
}
