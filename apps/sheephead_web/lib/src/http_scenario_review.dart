import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'scenario_review.dto.dart';
import 'scenario_review.interface.dart';

/// Scenarios through the server's `/scenarios/next` and
/// `/scenarios/answer`.
class HttpScenarioReview implements IScenarioReview {
  const HttpScenarioReview(this._server, [this._codec = const ProtocolCodec()]);

  final Uri _server;
  final IProtocolCodec _codec;
  static const _wait = Duration(seconds: 20);

  @override
  Future<ScenarioTicketDto?> next(String session) async {
    try {
      final response = await http
          .get(
            _server.replace(
              path: '/scenarios/next',
              queryParameters: {'session': session},
            ),
          )
          .timeout(_wait);
      if (response.statusCode != 200) return null;
      if (jsonDecode(response.body) case {
        'seed': final int seed,
        'seat': final int seat,
        'decision': final int decision,
        'aiChoice': final Object aiChoice,
      }) {
        final choice = _codec.decodeCommand(aiChoice, PlayerId(seat));
        if (choice == null) return null;
        return ScenarioTicketDto(
          seed: seed,
          seat: seat,
          decision: decision,
          aiChoice: choice,
        );
      }
      return null;
    } on Object {
      return null;
    }
  }

  @override
  Future<ScenarioOutcomeDto?> answer(
    String session,
    ScenarioTicketDto ticket, {
    required CommandDto choice,
    required String opinion,
    required String note,
  }) async {
    try {
      final response = await http
          .post(
            _server.resolve('/scenarios/answer'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'session': session,
              'seed': ticket.seed,
              'decision': ticket.decision,
              'choice': _codec.encodeCommand(choice),
              'opinion': opinion,
              'note': note,
            }),
          )
          .timeout(_wait);
      if (response.statusCode != 200) return null;
      if (jsonDecode(response.body) case {
        'better': final Object better,
        'aiPoints': final int aiPoints,
        'betterPoints': final int betterPoints,
      }) {
        final command = _codec.decodeCommand(better, PlayerId(ticket.seat));
        if (command == null) return null;
        return ScenarioOutcomeDto(
          better: command,
          aiPoints: aiPoints,
          betterPoints: betterPoints,
        );
      }
      return null;
    } on Object {
      return null;
    }
  }
}
