import '../ai/guide/bury_judge.interface.dart';
import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../hand_sorter.interface.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// Chop or not (C.11): the six cards a picker keeps after the AI's bury,
/// judged by the AI's chop count. Close to the line, half chops.
class ChopQuestionMaker implements IChoiceQuestionMaker {
  const ChopQuestionMaker(
    this._deck,
    this._partnerCard,
    this._counter,
    this._judge,
    this._sorter,
    this._shuffler,
  );

  final List<Card> _deck;
  final Card _partnerCard;
  final IPickCounter _counter;
  final IBuryJudge _judge;
  final IHandSorter _sorter;
  final IShuffler _shuffler;

  /// How far from the chop line a question may be.
  static const _near = 6;
  static const _maxDeals = 50000;
  static const _seatNames = ['first', 'second', 'third', 'last'];

  @override
  List<ChoiceQuestion> make(int count) {
    var chops = (count + 1) ~/ 2;
    var keeps = count ~/ 2;
    final questions = <ChoiceQuestion>[];
    for (var deal = 0; deal < _maxDeals && chops + keeps > 0; deal++) {
      final cards = _shuffler.shuffle(_deck);
      final hand = cards.sublist(0, 8);
      final seat = deal % 4;
      if (hand.contains(_partnerCard)) continue;
      final dealt = cards.sublist(0, 6);
      final picked = dealt.fold(0, (s, c) => s + _counter.value(c));
      if (picked < _counter.need(seat, dealt)) continue;
      final buried = _bury(hand);
      final kept = _without(buried, hand);
      final total = _judge.chopCount(kept);
      // The AI counts as if the lowest trump had gone; ask only when the
      // cards on screen count the same.
      final judged = _without(_judge.weakest(buried, hand), hand);
      if (_judge.chopCount(judged) != total) continue;
      final need = _judge.chopNeed(seat);
      if ((total - need).abs() > _near) continue;
      final isChop = total >= need;
      if (isChop ? chops == 0 : keeps == 0) continue;
      isChop ? chops-- : keeps--;
      questions.add((
        rows: [
          (
            label: 'You picked ${_seatNames[seat]} and keep these six',
            cards: _sorter.sort(kept),
          ),
        ],
        prompt: 'Chop and go alone?',
        options: const ['Chop: go alone', 'No chop: play with the partner'],
        answers: {isChop ? 0 : 1},
        why:
            'The six you keep count $total; our AI chops at $need or more '
            '(after picking ${_seatNames[seat]}). Alone you win or lose '
            'three times as much, so it takes a strong hand.',
      ));
    }
    return _shuffler.shuffle(questions);
  }

  List<Card> _bury(List<Card> hand) {
    List<Card>? best;
    var bestScore = 0;
    for (var i = 0; i < hand.length; i++) {
      for (var j = i + 1; j < hand.length; j++) {
        final score = _judge.score([hand[i], hand[j]], hand);
        if (best == null || score > bestScore) {
          best = [hand[i], hand[j]];
          bestScore = score;
        }
      }
    }
    return best!;
  }

  List<Card> _without(List<Card> gone, List<Card> cards) => [
    for (final c in cards)
      if (!gone.contains(c)) c,
  ];
}
