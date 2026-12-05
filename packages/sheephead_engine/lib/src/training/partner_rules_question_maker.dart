import '../card.dart';
import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// The rules of the partner card and chopping (C.8): who the partner is,
/// when you may chop, and announcing a buried partner card.
class PartnerRulesQuestionMaker implements IChoiceQuestionMaker {
  const PartnerRulesQuestionMaker(
    this._deck,
    this._partnerCard,
    this._loneMultiplier,
    this._shuffler,
  );

  final List<Card> _deck;
  final Card _partnerCard;
  final int _loneMultiplier;
  final IShuffler _shuffler;

  @override
  List<ChoiceQuestion> make(int count) {
    final j = _partnerCard.label;
    final templates = <ChoiceQuestion Function()>[
      () => _ask(
        hasJack: false,
        prompt: 'You picked this hand. Who is your partner?',
        right: 'Whoever holds the $j. Nobody knows yet',
        wrong: [
          'The player on your left',
          'The dealer',
          'Nobody: you always play alone',
        ],
        why:
            'Your partner is whoever holds the $j. They find out from their '
            'own hand; everyone else finds out when it is played.',
      ),
      () => _ask(
        hasJack: true,
        prompt: 'You picked and you hold the $j. Can you chop?',
        right: 'No',
        wrong: ['Yes', 'Only as the dealer'],
        why:
            'With the $j yourself there is no partner to cut off: you are '
            'playing alone already, and a chop would mislead the table.',
      ),
      () => _ask(
        hasJack: true,
        prompt: 'You picked and you keep the $j. Who is your partner?',
        right: 'Nobody: you play alone, and only you know it',
        wrong: [
          'The player on your left',
          'Whoever holds the other jacks',
          'The dealer',
        ],
        why:
            'The $j is the partner card, so holding it means you play '
            'alone. The others find out as the hand goes on.',
      ),
      () => _ask(
        hasJack: true,
        prompt: 'You want to bury the $j. What must you do?',
        right: 'Announce it: you play alone',
        wrong: [
          'Nothing: the bury is secret',
          'Give it to the player on your left',
          'You may not bury it',
        ],
        why:
            'Burying the $j removes any partner, so you must announce it: '
            'the table needs to know you are alone.',
      ),
      () => _ask(
        hasJack: false,
        showsHand: false,
        prompt: 'You picked without the $j and declare chop. What happens?',
        right: 'You play alone; whoever holds the $j is a defender',
        wrong: [
          'The $j holder still plays with you',
          'The hand is redealt',
          'The blind goes to the next player',
        ],
        why:
            'Chop means going alone: you cut off the partner, so the $j '
            'holder plays against you like everyone else.',
      ),
      () => _ask(
        hasJack: false,
        showsHand: false,
        prompt: 'Why would you chop?',
        right: 'Going alone pays $_loneMultiplier times as much',
        wrong: [
          'It lets you see the other hands',
          'It doubles the next hand',
          'You must chop with a good hand',
        ],
        why:
            'Alone, you collect $_loneMultiplier times the amount from each '
            'of the three defenders. Chop when your hand can win alone.',
      ),
    ];
    return [
      for (var i = 0; i < count; i++) _shuffler.shuffle(templates).first(),
    ];
  }

  ChoiceQuestion _ask({
    required bool hasJack,
    bool showsHand = true,
    required String prompt,
    required String right,
    required List<String> wrong,
    required String why,
  }) {
    final others = _shuffler.shuffle([
      for (final c in _deck)
        if (c != _partnerCard) c,
    ]);
    final hand = hasJack
        ? [_partnerCard, ...others.take(5)]
        : others.take(6).toList();
    final options = _shuffler.shuffle([right, ...wrong]);
    return (
      // A question about the rules alone shows no cards: a hand there
      // would suggest the answer depends on it.
      rows: [if (showsHand) (label: 'Your hand', cards: hand)],
      prompt: prompt,
      options: options,
      answers: {options.indexOf(right)},
      why: why,
    );
  }
}
