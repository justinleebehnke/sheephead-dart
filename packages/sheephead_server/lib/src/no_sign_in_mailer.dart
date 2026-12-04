import 'sign_in_mailer.interface.dart';

/// Sends nothing and says so: for a server with no mail service set up,
/// where nobody can sign in.
class NoSignInMailer implements ISignInMailer {
  const NoSignInMailer();

  @override
  Future<bool> sendSignInLink(String email, String code) async => false;
}
