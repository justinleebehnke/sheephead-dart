/// Moves a player from the app's old address to its new one. A browser
/// keeps each address's things apart, so they are carried over in the link.
abstract interface class IHandover {
  /// Where to send a player who opened the old address with [link] and has
  /// [kept] there.
  Uri leave(Uri link, Map<String, String> kept);

  /// Takes in whatever [link] carries, at the new address. The link without
  /// it.
  Uri arrive(Uri link);
}
