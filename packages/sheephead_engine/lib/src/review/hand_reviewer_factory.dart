import '../ai/ai_factory.interface.dart';
import '../game_config.dart';
import 'hand_reviewer.dart';
import 'hand_reviewer.interface.dart';
import 'hand_reviewer_factory.interface.dart';
import 'move_matcher.dart';

class HandReviewerFactory implements IHandReviewerFactory {
  const HandReviewerFactory(this._ais);
  final IAiFactory _ais;

  @override
  IHandReviewer create(GameConfig config) => HandReviewer(
    _ais.createAdvisor(config),
    MoveMatcher(_ais.createEqualCards(config)),
  );
}
