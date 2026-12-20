import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'daily_match.dto.dart';
import 'human_ranked.dto.dart';
import 'human_ranked.interface.dart';

class HttpHumanRanked implements IHumanRanked {
  HttpHumanRanked(this._server);

  final Uri _server;

  static const _wait = Duration(seconds: 20);

  @override
  Future<DailyTicketDto?> open(String session, {required int seats}) =>
      _seat('/human-ranked/open', {'session': session, 'seats': seats});

  @override
  Future<DailyTicketDto?> join(String session, String code) =>
      _seat('/human-ranked/join', {'session': session, 'code': code});

  @override
  Future<String?> current(String session) async {
    try {
      final url = _server.replace(
        path: '/human-ranked/current',
        queryParameters: {'session': session},
      );
      final response = await http.get(url).timeout(_wait);
      if (response.statusCode != 200) return null;
      return switch (jsonDecode(response.body)) {
        {'code': final String code} => code,
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  @override
  Future<List<HumanStandingRowDto>?> standings(String session) async {
    try {
      final url = _server.replace(
        path: '/human-ranked/standings',
        queryParameters: {'session': session},
      );
      final response = await http.get(url).timeout(_wait);
      if (response.statusCode != 200) return null;
      return switch (jsonDecode(response.body)) {
        {'rows': final List<Object?> rows} => [
          for (final row in rows)
            if (row case {
              'place': final int place,
              'name': final String name,
              'rating': final num rating,
              'matches': final int matches,
              'isProvisional': final bool isProvisional,
              'isMe': final bool isMe,
            })
              HumanStandingRowDto(
                place: place,
                name: name,
                rating: rating.toDouble(),
                matches: matches,
                isProvisional: isProvisional,
                isMe: isMe,
              ),
        ],
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  Future<DailyTicketDto?> _seat(String path, Map<String, Object?> body) async {
    try {
      final response = await http
          .post(
            _server.resolve(path),
            headers: {'content-type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(_wait);
      if (response.statusCode != 200) return null;
      return switch (jsonDecode(response.body)) {
        {
          'code': final String code,
          'token': final String token,
          'seat': final int seat,
        } =>
          DailyTicketDto(code: code, token: token, seat: seat, hand: 1),
        _ => null,
      };
    } on Object {
      return null;
    }
  }
}
