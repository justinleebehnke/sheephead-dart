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
  int answer(List<int> safestFirst) {
    final question = current;
    if (question == null) return 0;
    _next++;
    final ai = question.safestFirst;
    var outOfOrder = 0;
    for (var i = 0; i < safestFirst.length; i++) {
      for (var j = i + 1; j < safestFirst.length; j++) {
        if (ai.indexOf(safestFirst[i]) > ai.indexOf(safestFirst[j])) {
          outOfOrder++;
        }
      }
    }
    if (outOfOrder > 0) _mistakes++;
    return outOfOrder;
  }
}
