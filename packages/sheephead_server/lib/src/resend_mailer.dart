import 'dart:convert';

import 'http_poster.interface.dart';
import 'sign_in_mailer.interface.dart';

/// Mails sign-in links through Resend (https://resend.com). [linkBase] is
/// the web app's address with the code's parameter left open, e.g.
/// `https://play.sheephead.club/?signIn=`.
class ResendMailer implements ISignInMailer {
  const ResendMailer(
    this._poster, {
    required String apiKey,
    required String from,
    required String linkBase,
  }) : _apiKey = apiKey,
       _from = from,
       _linkBase = linkBase;

  final IHttpPoster _poster;
  final String _apiKey;
  final String _from;
  final String _linkBase;

  static final _endpoint = Uri.parse('https://api.resend.com/emails');

  @override
  Future<bool> sendSignInLink(String email, String code) async {
    final link = '$_linkBase${Uri.encodeQueryComponent(code)}';
    final status = await _poster.post(
      _endpoint,
      {'authorization': 'Bearer $_apiKey', 'content-type': 'application/json'},
      jsonEncode({
        'from': _from,
        'to': [email],
        'subject': 'Sign in to Sheephead',
        'text':
            'Follow this link to sign in to Sheephead:\n\n$link\n\n'
            'It works once, for 15 minutes. If you did not ask for it, '
            'ignore this email.',
        'html':
            '<p><a href="$link">Sign in to Sheephead</a></p>'
            '<p>The link works once, for 15 minutes. If you did not ask for '
            'it, ignore this email.</p>',
      }),
    );
    return status >= 200 && status < 300;
  }
}
