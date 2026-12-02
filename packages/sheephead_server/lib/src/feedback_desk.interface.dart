/// Takes in players' feedback, and hands it to the maintainer.
abstract interface class IFeedbackDesk {
  /// Keeps [body] if it is a report; returns its id, or null if refused.
  String? receive(Object? body);

  /// Every report, if [token] is the maintainer's; otherwise null.
  List<Map<String, Object?>>? reports(String token);
}
