import '../card.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';
import 'hand_simulator.interface.dart';

/// Finding the partner (C.14): the partner card is trump, so a player who
/// has shown out of trump cannot hold it.
class PartnerFindQuestionMaker implements IChoiceQuestionMaker {
  const PartnerFindQuestionMaker(
    this._simulator,
    this._trump,
    this._partnerCard,
    this._shuffler,
  );

  final IHandSimulator _simulator;
  final ITrumpEvaluator _trump;
  final Card _partnerCard;
  final IShuffler _shuffler;

  static const _seatNames = ['You', 'Left', 'Across', 'Right'];
  static const _maxDeals = 20000;

  @override
  List<ChoiceQuestion> make(int count) {
    final questions = <ChoiceQuestion>[];
    for (var deal = 0; deal < _maxDeals && questions.length < count; deal++) {
      final picker = 1 + deal % 3;
      final hand = _simulator.play(
        players: 4,
        handSize: 6,
        tricks: 1 + deal % 3,
        leader: picker,
      );
      final question = _ask(hand, picker);
      if (question != null) questions.add(question);
    }
    return questions;
  }

  ChoiceQuestion? _ask(SimHand hand, int picker) {
    final played = hand.tricks.expand((t) => t.cards);
    if (played.contains(_partnerCard)) return null;
    if (hand.hands[0].contains(_partnerCard)) return null;
    final others = [
      for (final s in [1, 2, 3])
        if (s != picker) s,
    ];
    final out = <int>{};
    for (final t in hand.tricks) {
      if (!_trump.isTrump(t.cards.first)) continue;
      for (var i = 1; i < 4; i++) {
        final seat = (t.leader + i) % 4;
        if (others.contains(seat) && !_trump.isTrump(t.cards[i])) {
          out.add(seat);
        }
      }
    }
    if (out.length != 1) return null;
    final target = out.single;
    final seats = _shuffler.shuffle(others);
    final j = _partnerCard.label;
    return (
      rows: [
        for (var i = 0; i < hand.tricks.length; i++)
          (
            label: 'Trick ${i + 1}: ${_seatNames[hand.tricks[i].leader]} led',
            cards: hand.tricks[i].cards,
          ),
        (label: 'Your hand (no $j)', cards: hand.hands[0]),
      ],
      prompt:
          '${_seatNames[picker]} picked. Who cannot be the partner '
          '(hold the $j)?',
      options: [for (final s in seats) _seatNames[s]],
      answers: {seats.indexOf(target)},
      why:
          '${_seatNames[target]} played fail on a trump lead, so has no '
          'trump, and the $j is trump. The partner is someone else (or the '
          '$j is in the blind and the picker is alone).',
    );
  }
}
