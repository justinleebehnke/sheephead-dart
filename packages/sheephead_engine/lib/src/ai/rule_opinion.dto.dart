/// One rule's verdict on one option: how much it favours it, and why.
class RuleOpinionDto {
  const RuleOpinionDto({required this.score, required this.reason});
  final int score;
  final String reason;
}
