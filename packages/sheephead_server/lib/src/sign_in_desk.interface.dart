/// Signs players in by email: a one-time link, then a session.
abstract interface class ISignInDesk {
  /// Mails a sign-in link to [email]; false if it is not an email.
  Future<bool> request(Object? email);

  /// The new session for a link's [code], or null if the code is unknown,
  /// used or too old.
  String? verify(String code);

  /// The email a [session] belongs to, or null if it is no session.
  String? emailFor(String session);
}
