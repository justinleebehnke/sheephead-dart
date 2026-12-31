import '../game_config.dart';
import 'hand_reviewer.interface.dart';

abstract interface class IHandReviewerFactory {
  /// A reviewer of hands played under [config], with the rules AI's
  /// opinions.
  IHandReviewer create(GameConfig config);
}
