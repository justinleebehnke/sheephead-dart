import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_web/src/server_about.dto.dart';
import 'package:sheephead_web/src/version_report.dart';

void main() {
  test('a matching server is reported plainly', () {
    // Given
    const server = ServerAboutDto(version: '0.2.0', build: 'abc123');

    // When
    final report = versionReport(
      appVersion: '0.2.0',
      appBuild: 'def456',
      expectedServer: '0.2.0',
      server: server,
    );

    // Then
    expect(report.lines, [
      'Web app 0.2.0 (build def456)',
      'Expects server 0.2.0',
      'Server 0.2.0 (build abc123)',
    ]);
    expect(report.isMismatch, isFalse);
  });

  test('a different server version is flagged', () {
    // Given
    const server = ServerAboutDto(version: '0.1.0', build: 'old');

    // When
    final report = versionReport(
      appVersion: '0.2.0',
      appBuild: 'dev',
      expectedServer: '0.2.0',
      server: server,
    );

    // Then
    expect(report.lines.last, contains('not the expected version'));
    expect(report.isMismatch, isTrue);
  });

  test('an unreachable server is flagged', () {
    final report = versionReport(
      appVersion: '0.2.0',
      appBuild: 'dev',
      expectedServer: '0.2.0',
      server: null,
    );

    expect(report.lines.last, 'Server: not reachable');
    expect(report.isMismatch, isTrue);
  });
}
