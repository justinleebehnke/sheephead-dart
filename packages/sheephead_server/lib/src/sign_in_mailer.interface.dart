/// Mails a player the one-time link that signs them in.
abstract interface class ISignInMailer {
  /// True once the mail is on its way; false if it could not be sent.
  Future<bool> sendSignInLink(String email, String code);
}
