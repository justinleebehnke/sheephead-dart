import 'star_rater.interface.dart';

/// Stars for agreeing with the AI, with no clock: three for agreeing every
/// time, two for up to [_allowed] differences, one otherwise.
class AgreementRater implements IStarRater {
  const AgreementRater(this._allowed);

  final int _allowed;

  @override
  int stars({required int mistakes, required Duration elapsed}) {
    if (mistakes == 0) return 3;
    return mistakes <= _allowed ? 2 : 1;
  }
}
