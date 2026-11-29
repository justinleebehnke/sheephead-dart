import '../../card.dart';
import '../../game_config.dart';
import '../../trump_evaluator.interface.dart';
import 'pick_pattern.dto.dart';
import 'pick_patterns.interface.dart';

/// The hands the strategy guide picks on. Strong ones first, then the
/// lighter shapes a well-placed seat may take a chance on.
class GuidePickPatterns implements IPickPatterns {
  const GuidePickPatterns(this._config, this._trump);

  final GameConfig _config;
  final ITrumpEvaluator _trump;

  @override
  PickPatternDto? match(List<Card> hand) {
    final top3 = _topCount(hand, 3);
    final top5 = _topCount(hand, 5);
    final trump = hand.where(_trump.isTrump).length;
    final hasBuryPoints = hand.any(
      (c) => !_trump.isTrump(c) && _trump.cardPoints(c) >= 10,
    );

    if (top3 >= 2) return _strong('two of the top three trump');
    if (top5 >= 2 && trump >= 3 && hasBuryPoints) {
      return _strong(
        'two of the top five trump, another trump and points to bury',
      );
    }
    if (top3 >= 1 && trump >= 4 && hasBuryPoints) {
      return _strong(
        'one of the top three trump, three other trump and points to bury',
      );
    }
    if (trump >= 5) return _strong('five middle-of-the-road trump');

    if (top5 >= 2 && trump >= 3) {
      return _light('two of the top five trump and another trump');
    }
    if (top3 >= 1 && trump >= 4) {
      return _light('one of the top three trump and three other trump');
    }
    if (trump >= 4) return _light('four trump');
    return null;
  }

  @override
  bool canBleedTrump(List<Card> hand) =>
      hand.where(_trump.isTrump).length >= 4 && _topCount(hand, 5) >= 1;

  int _topCount(List<Card> hand, int top) =>
      _config.trumpOrder.take(top).where(hand.contains).length;

  PickPatternDto _strong(String description) =>
      PickPatternDto(description: description, isStrong: true);

  PickPatternDto _light(String description) =>
      PickPatternDto(description: description, isStrong: false);
}
