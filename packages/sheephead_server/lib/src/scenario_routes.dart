import 'dart:convert';

import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:shelf/shelf.dart';

import 'routes.interface.dart';
import 'scenario_answer.dto.dart';
import 'scenario_desk.interface.dart';
import 'sign_in_desk.interface.dart';

/// Players reviewing the AI's decisions over HTTP:
///
///     GET  /scenarios/next?session=  → 200 {seed, seat, decision,
///                                    aiChoice}: the next scenario to
///                                    review, never what it cost; 404 when
///                                    none is left; 403 if not signed in
///     POST /scenarios/answer {session, seed, decision, choice, opinion,
///                            note} → 200 {better, aiPoints,
///                                    betterPoints}; 400 if refused; 403
///                                    if not signed in
///     GET  /scenarios/mine?session= → 200 {answers: [{seed, seat,
///                                    decision, aiChoice, choice, opinion,
///                                    note, at}]}: the player's latest
///                                    answer to each scenario, newest
///                                    first, to think again; 403 if not
///                                    signed in
///     POST /scenarios?token= {file}  → 200 when the maintainer's scenario
///                                    file is taken; 403 otherwise
///     GET  /scenarios/answers?token= → 200 {answers}: every answer, for
///                                    the maintainer; 404 otherwise
class ScenarioRoutes implements IRoutes {
  const ScenarioRoutes(this._accounts, this._desk, this._codec);

  final ISignInDesk _accounts;
  final IScenarioDesk _desk;
  final IProtocolCodec _codec;

  @override
  Future<Response?> route(Request request) async {
    final path = request.url.pathSegments;
    final method = request.method;
    final query = request.url.queryParameters;
    if (path case ['scenarios'] when method == 'POST') {
      return _desk.upload(query['token'] ?? '', await _body(request))
          ? _json(200, {'taken': true})
          : _json(403, {'error': 'Not taken.'});
    }
    if (path case ['scenarios', 'answers'] when method == 'GET') {
      final answers = _desk.answers(query['token'] ?? '');
      return answers == null
          ? _json(404, {'error': 'Not found.'})
          : _json(200, {'answers': answers});
    }
    if (path case ['scenarios', 'next'] when method == 'GET') {
      final email = _accounts.emailFor(query['session'] ?? '');
      if (email == null) return _json(403, {'error': 'Sign in to review.'});
      final s = _desk.next(email);
      return s == null
          ? _json(404, {'error': 'Nothing left to review.'})
          : _json(200, {
              'seed': s.seed,
              'seat': s.seat,
              'decision': s.decision,
              'aiChoice': _codec.encodeCommand(s.aiChoice),
            });
    }
    if (path case ['scenarios', 'mine'] when method == 'GET') {
      final email = _accounts.emailFor(query['session'] ?? '');
      if (email == null) return _json(403, {'error': 'Sign in to review.'});
      return _json(200, {
        'answers': [
          for (final m in _desk.mine(email))
            {
              'seed': m.scenario.seed,
              'seat': m.scenario.seat,
              'decision': m.scenario.decision,
              'aiChoice': _codec.encodeCommand(m.scenario.aiChoice),
              'choice': m.answer.choice,
              'opinion': m.answer.opinion,
              'note': m.answer.note,
              'at': m.at,
            },
        ],
      });
    }
    if (path case ['scenarios', 'answer'] when method == 'POST') {
      final body = await _body(request);
      final session = body['session'];
      final email = session is String ? _accounts.emailFor(session) : null;
      if (email == null) return _json(403, {'error': 'Sign in to review.'});
      final answer = _readAnswer(body);
      final s = answer == null ? null : _desk.answer(email, answer);
      return s == null
          ? _json(400, {'error': 'Not taken.'})
          : _json(200, {
              'better': _codec.encodeCommand(s.better),
              'aiPoints': s.aiPoints,
              'betterPoints': s.betterPoints,
            });
    }
    return null;
  }

  ScenarioAnswerDto? _readAnswer(Map<String, Object?> body) {
    if (body case {
      'seed': final int seed,
      'decision': final int decision,
      'choice': final Map<String, Object?> choice,
      'opinion': final String opinion,
    }) {
      final note = body['note'];
      return ScenarioAnswerDto(
        seed: seed,
        decision: decision,
        choice: choice,
        opinion: opinion,
        note: note is String ? note : '',
      );
    }
    return null;
  }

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
