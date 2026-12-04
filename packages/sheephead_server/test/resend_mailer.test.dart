import 'dart:convert';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakePoster implements IHttpPoster {
  _FakePoster(this.status);
  final int status;
  Uri? url;
  Map<String, String>? headers;
  Map<String, Object?>? body;

  @override
  Future<int> post(Uri url, Map<String, String> headers, String body) async {
    this.url = url;
    this.headers = headers;
    this.body = jsonDecode(body) as Map<String, Object?>;
    return status;
  }
}

ResendMailer _mailer(IHttpPoster poster) => ResendMailer(
  poster,
  apiKey: 're_key',
  from: 'Sheephead <play@sheephead.club>',
  linkBase: 'https://play.sheephead.club/?signIn=',
);

void main() {
  test('sends the email through Resend with the API key', () async {
    // Given
    final poster = _FakePoster(200);

    // When
    await _mailer(poster).sendSignInLink('ann@example.com', 'abc123');

    // Then
    expect(poster.url, Uri.parse('https://api.resend.com/emails'));
    expect(poster.headers, {
      'authorization': 'Bearer re_key',
      'content-type': 'application/json',
    });
    expect(poster.body!['from'], 'Sheephead <play@sheephead.club>');
    expect(poster.body!['to'], ['ann@example.com']);
  });

  test('the email carries the sign-in link with its code', () async {
    // Given
    final poster = _FakePoster(200);

    // When
    await _mailer(poster).sendSignInLink('ann@example.com', 'abc123');

    // Then
    const link = 'https://play.sheephead.club/?signIn=abc123';
    expect(poster.body!['text'], contains(link));
    expect(poster.body!['html'], contains('href="$link"'));
  });

  test('a send Resend accepts is a success; any other answer is not', () async {
    // Then
    expect(
      await _mailer(_FakePoster(200)).sendSignInLink('a@b.co', 'c'),
      isTrue,
    );
    expect(
      await _mailer(_FakePoster(422)).sendSignInLink('a@b.co', 'c'),
      isFalse,
    );
    expect(
      await _mailer(_FakePoster(0)).sendSignInLink('a@b.co', 'c'),
      isFalse,
    );
  });

  test(
    'Resend\'s answers from 200 to 299 are successes, and only those',
    () async {
      // When
      final answers = [
        for (final status in const [199, 200, 299, 300])
          await _mailer(_FakePoster(status)).sendSignInLink('a@b.co', 'c'),
      ];

      // Then
      expect(answers, [false, true, true, false]);
    },
  );
}
