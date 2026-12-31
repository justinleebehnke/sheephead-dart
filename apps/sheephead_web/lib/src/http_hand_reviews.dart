import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'hand_reviews.interface.dart';

/// The finished hands of a table on the server, for the holder of a seat
/// there.
class HttpHandReviews implements IHandReviews {
  const HttpHandReviews(this._server, this._codec, this._code, this._token);

  final Uri _server;
  final IHandReviewCodec _codec;
  final String _code;
  final String _token;

  static const _wait = Duration(seconds: 20);

  @override
  Future<HandReviewDto?> review(int number) async {
    try {
      final response = await http
          .get(
            _server
                .resolve('/tables/$_code/hands/$number/review')
                .replace(queryParameters: {'token': _token}),
          )
          .timeout(_wait);
      return response.statusCode == 200
          ? _codec.decode(jsonDecode(response.body))
          : null;
    } on Object {
      return null;
    }
  }
}
