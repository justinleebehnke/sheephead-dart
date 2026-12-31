import 'package:sheephead_protocol/sheephead_protocol.dart';

/// This web app's version. Bump it with each release of the app.
const String webAppVersion = '0.3.13';

/// Which build this is, e.g. a git commit, set with
/// `flutter build web --dart-define=BUILD=abc1234`.
const String webAppBuild = String.fromEnvironment('BUILD', defaultValue: 'dev');

/// The server version this app was built to talk to.
const String expectedServerVersion = sheepheadVersion;
