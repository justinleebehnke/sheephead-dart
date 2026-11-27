abstract interface class ITokenSource {
  /// A secret that proves which seat a connection belongs to.
  String token();

  /// A short code people can read out to friends.
  String tableCode();
}
