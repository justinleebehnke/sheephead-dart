import 'choice_drill.interface.dart';
import 'choice_question.dart';
import 'choice_question_maker.interface.dart';

class ChoiceDrill implements IChoiceDrill {
  ChoiceDrill(IChoiceQuestionMaker maker, int count)
    : _questions = maker.make(count);

  final List<ChoiceQuestion> _questions;
  int _next = 0;
  int _mistakes = 0;

  @override
  ChoiceQuestion? get current =>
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
    final isRight = question.answers.contains(index);
    if (!isRight) _mistakes++;
    return isRight;
  }
}
