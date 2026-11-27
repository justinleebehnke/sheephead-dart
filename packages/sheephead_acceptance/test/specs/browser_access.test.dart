import 'package:test/test.dart';

import '../support/harness.dart';

/// The web app runs on another host (play.sheephead.club), so browsers ask
/// the API for permission first (CORS).
void main() {
  final game = useServer();
  const origin = 'https://play.sheephead.club';

  test('a browser\'s preflight is allowed', () async {
    final response = await game().driver.preflight('/tables', origin: origin);

    expect(response.status, anyOf(200, 204));
    expect(response.headers['access-control-allow-origin'], '*');
    expect(response.headers['access-control-allow-methods'], contains('POST'));
    expect(
      response.headers['access-control-allow-headers'],
      contains('content-type'),
    );
  });

  test('a cross-site request gets an answer the browser may read', () async {
    final response = await game().driver.postFrom(origin, '/tables', {});

    expect(response.status, 201);
    expect(response.headers['access-control-allow-origin'], '*');
  });

  test('errors are readable cross-site too', () async {
    final response = await game().driver.postFrom(
      origin,
      '/tables/ZZZZ/seats',
      {'name': 'Eve'},
    );

    expect(response.status, 404);
    expect(response.headers['access-control-allow-origin'], '*');
  });
}
