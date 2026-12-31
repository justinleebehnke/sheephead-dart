import 'dart:convert';

import 'package:http/http.dart' as http;

import 'account.interface.dart';
import 'opened_session.dto.dart';
import 'who_am_i.dto.dart';

/// Signs in through the server's `/login`, `/login/verify` and `/me`.
class HttpAccount implements IAccount {
  const HttpAccount(this._server);

  final Uri _server;
  static const _wait = Duration(seconds: 20);

  @override
  Future<bool> requestLink(String email) async =>
      (await _post('/login', {'email': email}))?.statusCode == 200;

  @override
  Future<OpenedSessionDto> verify(String code) async {
    final response = await _post('/login/verify', {'code': code});
    if (response?.statusCode == 403) {
      return const OpenedSessionDto(isReached: true);
    }
    if (response?.statusCode != 200) {
      return const OpenedSessionDto(isReached: false);
    }
    return switch (jsonDecode(response!.body)) {
      {'session': final String session} => OpenedSessionDto(
        isReached: true,
        session: session,
      ),
      _ => const OpenedSessionDto(isReached: false),
    };
  }

  @override
  Future<bool> chooseName(String session, String name) async =>
      (await _post('/me/name', {
        'session': session,
        'name': name,
      }))?.statusCode ==
      200;

  @override
  Future<WhoAmIDto> whoAmI(String session) async {
    try {
      final url = _server.replace(
        path: '/me',
        queryParameters: {'session': session},
      );
      final response = await http.get(url).timeout(_wait);
      if (response.statusCode == 404) return const WhoAmIDto(isReached: true);
      if (response.statusCode != 200) return const WhoAmIDto(isReached: false);
      return switch (jsonDecode(response.body)) {
        {'email': final String email} && final json => WhoAmIDto(
          isReached: true,
          email: email,
          name: json['name'] as String?,
        ),
        _ => const WhoAmIDto(isReached: false),
      };
    } on Object {
      return const WhoAmIDto(isReached: false);
    }
  }

  Future<http.Response?> _post(String path, Map<String, Object?> body) async {
    try {
      return await http
          .post(
            _server.resolve(path),
            headers: {'content-type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(_wait);
    } on Object {
      return null;
    }
  }
}
