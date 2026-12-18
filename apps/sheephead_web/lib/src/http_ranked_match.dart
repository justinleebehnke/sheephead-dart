import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'daily_match.dto.dart';
import 'ranked_match.dto.dart';
import 'ranked_match.interface.dart';

class HttpRankedMatch implements IRankedMatch {
  HttpRankedMatch(this._server);

  final Uri _server;

  static const _wait = Duration(seconds: 20);

  @override
  Future<DailyTicketDto?> play(String session) async {
    try {
      final response = await http
          .post(
            _server.resolve('/ranked/play'),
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
  Future<RankedMatchDto?> match(String session) async {
    try {
      final url = _server.replace(
        path: '/ranked/match',
        queryParameters: {'session': session},
      );
      final response = await http.get(url).timeout(_wait);
      if (response.statusCode != 200) return null;
      return switch (jsonDecode(response.body)) {
        {
          'length': final int length,
          'hands': final List<Object?> hands,
          'rating': {
            'hands': final int rated,
            'perHand': final num perHand,
            'isProvisional': final bool isProvisional,
          },
        } =>
          RankedMatchDto(
            length: length,
            rating: RankedRatingDto(
              hands: rated,
              perHand: perHand.toDouble(),
              isProvisional: isProvisional,
            ),
            hands: [
              for (final hand in hands)
                if (hand case {
                  'points': final int points,
                  'ai': final int ai,
                  'vsAi': final int vsAi,
                  'hasLeft': final bool hasLeft,
                })
                  RankedHandDto(
                    points: points,
                    ai: ai,
                    vsAi: vsAi,
                    hasLeft: hasLeft,
                  ),
            ],
          ),
        _ => null,
      };
    } on Object {
      return null;
    }
  }

  @override
  Future<List<RankedStandingRowDto>?> standings(
    String session, {
    required bool allTime,
  }) async {
    try {
      final url = _server.replace(
        path: '/ranked/standings',
        queryParameters: {
          'session': session,
          'period': allTime ? 'all' : 'week',
        },
      );
      final response = await http.get(url).timeout(_wait);
      if (response.statusCode != 200) return null;
      return switch (jsonDecode(response.body)) {
        {'rows': final List<Object?> rows} => [
          for (final row in rows)
            if (row case {
              'place': final int place,
              'name': final String name,
              'hands': final int hands,
              'perHand': final num perHand,
              'isMe': final bool isMe,
            })
              RankedStandingRowDto(
                place: place,
                name: name,
                hands: hands,
                perHand: perHand.toDouble(),
                isMe: isMe,
              ),
        ],
        _ => null,
      };
    } on Object {
      return null;
    }
  }
}
