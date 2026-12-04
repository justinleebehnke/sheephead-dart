import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'name_desk.interface.dart';
import 'sign_in_desk.interface.dart';
import 'routes.interface.dart';

/// Signing in over HTTP:
///
///     POST /login {email}       → 200 once a sign-in link is mailed;
///                                 400 if it is not an email
///     POST /login/verify {code} → 200 {session}; 403 if the code is
///                                 unknown, used or too old
///     GET  /me?session=         → 200 {email, name?}; 404 if no session
///     POST /me/name {session, name} → 200 {name}; 400 if the name is
///                                 refused; 404 if no session
class SignInRoutes implements IRoutes {
  const SignInRoutes(this._desk, this._names);

  final ISignInDesk _desk;
  final INameDesk _names;

  @override
  Future<Response?> route(Request request) async {
    final path = request.url.pathSegments;
    final method = request.method;
    if (path case ['login'] when method == 'POST') {
      final email = (await _body(request))['email'];
      return await _desk.request(email)
          ? _json(200, {'sent': true})
          : _json(400, {'error': 'That is not an email.'});
    }
    if (path case ['login', 'verify'] when method == 'POST') {
      final code = (await _body(request))['code'];
      final session = code is String ? _desk.verify(code) : null;
      return session == null
          ? _json(403, {'error': 'That link has expired or was used.'})
          : _json(200, {'session': session});
    }
    if (path case ['me'] when method == 'GET') {
      final email = _desk.emailFor(
        request.url.queryParameters['session'] ?? '',
      );
      if (email == null) return _json(404, {'error': 'Not signed in.'});
      final name = _names.nameFor(email);
      return _json(200, {'email': email, 'name': ?name});
    }
    if (path case ['me', 'name'] when method == 'POST') {
      final body = await _body(request);
      final session = body['session'];
      final email = session is String ? _desk.emailFor(session) : null;
      if (email == null) return _json(404, {'error': 'Not signed in.'});
      return _names.choose(email, body['name'])
          ? _json(200, {'name': _names.nameFor(email)})
          : _json(400, {'error': 'A name is 2 to 20 characters.'});
    }
    return null;
  }

  /// The request's JSON object, or an empty one if it has none.
  Future<Map<String, Object?>> _body(Request request) async {
    try {
      final json = jsonDecode(await request.readAsString());
      return json is Map<String, Object?> ? json : const {};
    } on FormatException {
      return const {};
    }
  }

  Response _json(int status, Map<String, Object?> body) => Response(
    status,
    body: jsonEncode(body),
    headers: {'content-type': 'application/json'},
  );
}
