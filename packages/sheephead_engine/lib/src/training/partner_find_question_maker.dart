import '../card.dart';
import '../shuffler.interface.dart';
import '../trump_evaluator.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';
import 'hand_simulator.interface.dart';

/// Finding the partner (C.14): the partner card is trump, so a fail card on
/// a trump lead says "not me". One trick at a time, and the card itself is
/// tapped: spotting it is the lesson, not working out who sat where.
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
      final picker = _shuffler.shuffle([1, 2, 3]).first;
      final trick = _simulator
          .play(players: 4, handSize: 6, tricks: 1, leader: picker)
          .tricks
          .single;
      final question = _ask(trick.cards, picker);
      if (question != null) questions.add(question);
    }
    return questions;
  }

  ChoiceQuestion? _ask(List<Card> cards, int picker) {
    if (!_trump.isTrump(cards.first) || cards.contains(_partnerCard)) {
      return null;
    }
    final mine = cards[(4 - picker) % 4];
    final gaveAway = [
      for (final c in cards)
        if (!_trump.isTrump(c)) c,
    ];
    if (gaveAway.length != 1 || gaveAway.single == mine) return null;
    final who = _seatNames[(picker + cards.indexOf(gaveAway.single)) % 4];
    final j = _partnerCard.label;
    return (
      rows: [
        (
          label:
              'Trick: ${_seatNames[picker]} picked and led; '
              'you played the ${mine.label}',
          cards: cards,
        ),
      ],
      prompt: 'Tap the card that says "I am not the partner"',
      options: [for (final c in cards) c.label],
      answers: {cards.indexOf(gaveAway.single)},
      why:
          '$who played fail on a trump lead, so has no trump, and the $j is '
          'trump. Look for the partner elsewhere.',
    );
  }
}
