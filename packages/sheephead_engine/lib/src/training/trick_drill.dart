import 'trick_drill.interface.dart';
import 'trick_question.dart';
import 'trick_question_maker.interface.dart';

class TrickDrill implements ITrickDrill {
  TrickDrill(ITrickQuestionMaker maker, int count)
    : _questions = maker.make(count);

  final List<TrickQuestion> _questions;
  int _next = 0;
  int _mistakes = 0;

  @override
  TrickQuestion? get current =>
      _next < _questions.length ? _questions[_next] : null;

  @override
  int get remaining => _questions.length - _next;

  @override
  int get mistakes => _mistakes;

  @override
  bool answer(int index) {
    final question = current;
    if (question == null) return false;
    _next++;
    final isRight = question.winner == index;
    if (!isRight) _mistakes++;
    return isRight;
  }
}
