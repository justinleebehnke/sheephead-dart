import 'server_about.dto.dart';

/// The lines of the version footer, and whether the server is not the
/// version this app expects.
({List<String> lines, bool isMismatch}) versionReport({
  required String appVersion,
  required String appBuild,
  required String expectedServer,
  required ServerAboutDto? server,
}) {
  final app = 'Web app $appVersion (build $appBuild)';
  final expects = 'Expects server $expectedServer';
  if (server == null) {
    return (lines: [app, expects, 'Server: not reachable'], isMismatch: true);
  }
  final isMismatch = server.version != expectedServer;
  return (
    lines: [
      app,
      expects,
      'Server ${server.version} (build ${server.build})'
          '${isMismatch ? ' — not the expected version; online play may not work' : ''}',
    ],
    isMismatch: isMismatch,
  );
}
