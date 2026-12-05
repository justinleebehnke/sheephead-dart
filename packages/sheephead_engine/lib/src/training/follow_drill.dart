import '../card.dart';
import 'follow_drill.interface.dart';
import 'follow_question.dart';
import 'follow_question_maker.interface.dart';

class FollowDrill implements IFollowDrill {
  FollowDrill(IFollowQuestionMaker maker, int count)
    : _questions = maker.make(count);

  final List<FollowQuestion> _questions;
  int _next = 0;
  int _mistakes = 0;

  @override
  FollowQuestion? get current =>
      _next < _questions.length ? _questions[_next] : null;

  @override
  int get remaining => _questions.length - _next;

  @override
  int get mistakes => _mistakes;

  @override
  bool answer(Set<Card> chosen) {
    final question = current;
    if (question == null) return false;
    _next++;
    final legal = question.legal.toSet();
    final isRight = chosen.length == legal.length && chosen.containsAll(legal);
    if (!isRight) _mistakes++;
    return isRight;
  }
}
