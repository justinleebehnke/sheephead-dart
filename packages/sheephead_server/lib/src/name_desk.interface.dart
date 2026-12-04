/// The names players choose to be known by at the table.
abstract interface class INameDesk {
  /// The name [email] chose, or null if none yet.
  String? nameFor(String email);

  /// Gives [email] the name [name], trimmed; false, and nothing changed,
  /// unless it is 2 to 20 characters.
  bool choose(String email, Object? name);
}
