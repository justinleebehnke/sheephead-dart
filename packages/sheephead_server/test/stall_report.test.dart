import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

void main() {
  test('a decision run out of time is reported as that seat stalling', () {
    // Given
    final report = StallReport();
    final stalled = <int>[];
    report.stalled.listen(stalled.add);

    // When
    report.expire(2);

    // Then
    expect(stalled, [2]);
  });
}
