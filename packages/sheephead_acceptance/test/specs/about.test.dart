import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('the server says which version it is', () async {
    final about = await game().driver.get('/about');

    expect(about.status, 200);
    expect(about.body['name'], 'sheephead-api');
    expect(about.body['version'], sheepheadVersion);
    expect(about.body['build'], isA<String>());
  });

  test('a browser on another site may ask', () async {
    final about = await game().driver.get('/about');

    expect(about.headers['access-control-allow-origin'], '*');
  });
}
