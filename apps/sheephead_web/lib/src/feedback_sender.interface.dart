/// Sends a player's feedback report to the maintainer.
abstract interface class IFeedbackSender {
  /// The report's id once received; null if it could not be sent.
  Future<String?> send(Map<String, Object?> report);
}
