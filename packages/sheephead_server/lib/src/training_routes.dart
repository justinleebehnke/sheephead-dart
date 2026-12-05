import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'routes.interface.dart';
import 'sign_in_desk.interface.dart';
import 'training_desk.interface.dart';

/// A signed-in player's training progress over HTTP:
///
///     GET  /me/training?session=          → 200 {progress} (null if none);
///                                           404 if no session
///     POST /me/training {session, progress} → 200; 400 if refused;
///                                           404 if no session
class TrainingRoutes implements IRoutes {
  const TrainingRoutes(this._accounts, this._training);

  final ISignInDesk _accounts;
  final ITrainingDesk _training;

  @override
  Future<Response?> route(Request request) async {
    if (request.url.pathSegments case ['me', 'training']) {
      return switch (request.method) {
        'GET' => _read(request),
        'POST' => await _save(request),
        _ => null,
      };
    }
    return null;
  }

  Response _read(Request request) {
    final email = _accounts.emailFor(
      request.url.queryParameters['session'] ?? '',
    );
    if (email == null) return _json(404, {'error': 'Not signed in.'});
    return _json(200, {'progress': _training.progressFor(email)});
  }

  Future<Response> _save(Request request) async {
    final body = await _body(request);
    final session = body['session'];
    final email = session is String ? _accounts.emailFor(session) : null;
    if (email == null) return _json(404, {'error': 'Not signed in.'});
    return _training.save(email, body['progress'])
        ? _json(200, {'saved': true})
        : _json(400, {'error': 'That is not training progress.'});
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
