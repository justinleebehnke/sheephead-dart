import 'pick_drill.interface.dart';
import 'pick_question.dart';
import 'pick_question_maker.interface.dart';

class PickDrill implements IPickDrill {
  PickDrill(IPickQuestionMaker maker, PickLevel level, int count)
    : _questions = maker.make(level, count);

  final List<PickQuestion> _questions;
  int _next = 0;
  int _mistakes = 0;

  @override
  PickQuestion? get current =>
      _next < _questions.length ? _questions[_next] : null;

  @override
  int get remaining => _questions.length - _next;

  @override
  int get mistakes => _mistakes;

  @override
  bool answer({required bool isPick}) {
    final question = current;
    if (question == null) return false;
    _next++;
    final isRight = question.isPick == isPick;
    if (!isRight) _mistakes++;
    return isRight;
  }
}
