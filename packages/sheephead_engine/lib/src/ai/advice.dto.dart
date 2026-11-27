import '../command.dto.dart';

/// A recommended action with the reasoning behind it, so the same advice
/// can drive an AI seat and coach a human.
class AdviceDto {
  const AdviceDto({
    required this.command,
    required this.summary,
    required this.reasons,
  });

  final CommandDto command;

  /// What to do, in a few words: "Pick", "Play Q♣".
  final String summary;

  /// Why, one sentence per contributing rule.
  final List<String> reasons;
}
