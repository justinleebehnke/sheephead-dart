import 'dart:convert';

import 'package:http/http.dart' as http;

import 'server_about.dto.dart';
import 'server_info.interface.dart';

class HttpServerInfo implements IServerInfo {
  const HttpServerInfo(this._server);

  final Uri _server;

  @override
  Future<ServerAboutDto?> about() async {
    try {
      final response = await http
          .get(_server.resolve('/about'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      if (json case {
        'version': final String version,
        'build': final String build,
      }) {
        return ServerAboutDto(version: version, build: build);
      }
      return null;
    } on Object {
      return null;
    }
  }
}
