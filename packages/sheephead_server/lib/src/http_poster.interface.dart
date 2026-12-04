/// Posts to another service over HTTP.
abstract interface class IHttpPoster {
  /// The response's status code, or 0 if the service could not be reached.
  Future<int> post(Uri url, Map<String, String> headers, String body);
}
