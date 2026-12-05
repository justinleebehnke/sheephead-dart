import '../shuffler.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

/// Doubles (C.18): what queues a doubles hand and what it pays.
class DoublesQuestionMaker implements IChoiceQuestionMaker {
  const DoublesQuestionMaker(this._seatCount, this._shuffler);

  final int _seatCount;
  final IShuffler _shuffler;

  @override
  List<ChoiceQuestion> make(int count) {
    final n = _seatCount;
    final templates = <ChoiceQuestion>[
      _rule(
        'Everyone passes. What happens?',
        'The same dealer deals again, and that hand is doubles',
        ['The next dealer deals a normal hand', 'The dealer must pick'],
        'An all-pass is redealt by the same dealer, and the redeal is a '
            'doubles hand.',
      ),
      _rule(
        'The card dealt last to the dealer is the K♦. What happens?',
        'A round of doubles: $n hands, starting with this one',
        ['Nothing special', 'Only this hand is doubles', 'The hand is redealt'],
        'The K♦ as the cut card starts a round of doubles ($n hands, one per '
            'seat), and this hand is the first of them.',
      ),
      _rule(
        'A hand ends 60 to 60. What happens?',
        'A round of doubles starts with the next hand',
        ['The picker wins', 'The hand is replayed', 'Nothing'],
        '60/60 is a loss for the picker, and it queues a round of doubles '
            '($n hands) starting next hand.',
      ),
      _rule(
        'How much more does a doubles hand pay?',
        'Twice as much',
        ['Three times as much', 'Four times as much', 'The same'],
        'A doubles hand always pays ×2, never more, however many doubles '
            'are queued.',
      ),
      _rule(
        'During a round of doubles, everyone passes on a doubles hand. What '
            'happens?',
        'The redeal is doubles and one more doubles hand is queued',
        ['The round of doubles ends', 'The redeal pays ×4'],
        'Each trigger adds to the queue of doubles hands; a hand still pays '
            'only ×2.',
      ),
    ];
    return [for (var i = 0; i < count; i++) _shuffler.shuffle(templates).first];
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
}
