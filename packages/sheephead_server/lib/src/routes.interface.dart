import 'package:shelf/shelf.dart';

/// A group of HTTP routes the API asks before its own.
abstract interface class IRoutes {
  /// The response, or null if [request] is not one of these routes.
  Future<Response?> route(Request request);
}
