import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'daily_match.dto.dart';
import 'tournament.dto.dart';
import 'tournament.interface.dart';

class HttpTournament implements ITournament {
  HttpTournament(this._server);

  final Uri _server;

  static const _wait = Duration(seconds: 20);

  @override
  Future<TournamentProgressDto?> progress(String session) async =>
      switch (await _get('/tournament', session)) {
        {
          'name': final String name,
          'endsAt': final String endsAt,
          'isOpen': final bool isOpen,
          'length': final int length,
          'played': final int played,
          'points': final int points,
        } =>
          TournamentProgressDto(
            name: name,
            endsAt: endsAt,
            isOpen: isOpen,
            length: length,
            played: played,
            points: points,
          ),
        _ => null,
      };

  @override
  Future<DailyTicketDto?> play(String session) async {
    try {
      final response = await http
          .post(
            _server.resolve('/tournament/play'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({'session': session}),
          )
          .timeout(_wait);
      if (response.statusCode != 200) return null;
      return switch (jsonDecode(response.body)) {
        {
          'code': final String code,
          'token': final String token,
          'seat': final int seat,
          'hand': final int hand,
        } =>
          DailyTicketDto(code: code, token: token, seat: seat, hand: hand),
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  @override
  Future<List<TournamentStandingRowDto>?> standings(String session) async =>
      switch (await _get('/tournament/standings', session)) {
        {'rows': final List<Object?> rows} => [
          for (final row in rows)
            if (row case {
              'place': final int place,
              'name': final String name,
              'played': final int played,
              'points': final int points,
              'isMe': final bool isMe,
            })
              TournamentStandingRowDto(
                place: place,
                name: name,
                played: played,
                points: points,
                isMe: isMe,
              ),
        ],
        _ => null,
      };

  /// The JSON at [path] for [session]; null if refused or unreachable.
  Future<Object?> _get(String path, String session) async {
    try {
      final response = await http
          .get(
            _server.replace(path: path, queryParameters: {'session': session}),
          )
          .timeout(_wait);
      return response.statusCode == 200 ? jsonDecode(response.body) : null;
    } on Object {
      return null;
    }
  }
}
