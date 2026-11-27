import 'server_about.dto.dart';

abstract interface class IServerInfo {
  /// Null when the server cannot be reached or gives no readable answer.
  Future<ServerAboutDto?> about();
}
