import '../ai/principles/pick_counter.interface.dart';
import '../card.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// Stealing the blind (C.17): who is offered it, what it means, and, by
/// the AI's count, whether to take it.
class StealQuestionMaker implements IChoiceQuestionMaker {
  const StealQuestionMaker(
    this._deck,
    this._partnerCard,
    this._counter,
    this._shuffler,
  );

  final List<Card> _deck;
  final Card _partnerCard;
  final IPickCounter _counter;
  final IShuffler _shuffler;

  static const _seats = ['first', 'second', 'third'];

  @override
  List<ChoiceQuestion> make(int count) {
    final rules = <ChoiceQuestion Function()>[
      () {
        final picker = _shuffler.shuffle([0, 1, 2]).first;
        final after = 3 - picker;
        return _rule(
          'The ${_seats[picker]} player to choose picked. How many players '
              'are offered the steal?',
          '$after',
          ['0', '1', '2', '3']..remove('$after'),
          'Only players who never had a chance to pick are offered it: the '
              'ones after the picker, ending with the dealer.',
        );
      },
      () => _rule(
        'The dealer picked. Who is offered the steal?',
        'Nobody',
        ['The player on the dealer\'s left', 'Everyone', 'The partner'],
        'Everyone else already had a chance to pick, so nobody is offered '
            'the steal.',
      ),
      () => _rule(
        'The picker declared chop. Is a steal offered?',
        'No',
        ['Yes, to everyone after the picker', 'Only to the dealer'],
        'A picker who goes alone openly (a chop, or burying the J♦) is '
            'never stolen from.',
      ),
      () => _rule(
        'You steal the blind. What happens?',
        'You play alone, without seeing the blind',
        [
          'You take the blind into your hand',
          'You become the picker\'s partner',
          'The hand is redealt',
        ],
        'Stealing means going alone against everyone. You never see the '
            'blind; it stays with the picker\'s bury.',
      ),
    ];
    return [
      for (var i = 0; i < count; i++)
        i.isEven ? _shuffler.shuffle(rules).first() : _worthIt(),
    ];
  }

  ChoiceQuestion _rule(
    String prompt,
    String right,
    List<String> wrong,
    String why,
  ) {
    final options = _shuffler.shuffle([right, ...wrong]);
    return (
      rows: const [],
      prompt: prompt,
      options: options,
      answers: {options.indexOf(right)},
      why: why,
    );
  }

  ChoiceQuestion _worthIt() {
    final hand = _shuffler.shuffle(_deck).sublist(0, 6);
    final total = hand.fold(0, (s, c) => s + _counter.stealValue(c));
    final need = _counter.stealNeed();
    return (
      rows: [(label: 'Your hand', cards: hand)],
      prompt: 'You are offered the steal. Take it?',
      options: const ['Steal', 'Decline'],
      answers: {total >= need ? 0 : 1},
      why:
          'Your count is $total; our AI steals at $need or more. Stealing is '
          'going alone without the blind, so it takes a very strong hand.'
          '${hand.contains(_partnerCard) ? ' The ${_partnerCard.label} counts '
                    '${_counter.stealValue(_partnerCard)} here, like any '
                    'jack: you are alone anyway.' : ''}',
    );
  }
}
