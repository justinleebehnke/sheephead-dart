import 'dart:convert';

import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:shelf/shelf.dart';

import 'routes.interface.dart';
import 'table_registry.interface.dart';

/// Looking back through a finished hand, for anyone at its table:
///
///     GET /tables/{code}/hands/{number}/review?token= → 200 {steps}, every
///         card open; 401 without a seat's (or an observer's) token; 404 for
///         a hand not over yet or no longer kept
class HandReviewRoutes implements IRoutes {
  const HandReviewRoutes(this._tables, this._codec);

  final ITableRegistry _tables;
  final IHandReviewCodec _codec;

  @override
  Future<Response?> route(Request request) async {
    if (request.method != 'GET') return null;
    if (request.url.pathSegments case [
      'tables',
      final code,
      'hands',
      final number,
      'review',
    ]) {
      final table = _tables.find(code);
      if (table == null) return _json(404, {'error': 'No table "$code".'});
      final token = request.url.queryParameters['token'] ?? '';
      if (table.seatFor(token) == null && table.observerFor(token) == null) {
        return _json(401, {'error': 'Unknown seat token.'});
      }
      final review = table.reviewHand(int.tryParse(number) ?? 0);
      return review == null
          ? _json(404, {'error': 'That hand can\'t be reviewed.'})
          : _json(200, _codec.encode(review));
    }
    return null;
  }

  Response _json(int status, Map<String, Object?> body) => Response(
    status,
    body: jsonEncode(body),
    headers: {'content-type': 'application/json'},
  );
}
