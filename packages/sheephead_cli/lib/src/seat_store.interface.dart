/// Remembers which seat this player holds at each table, so running the same
/// `--join` again — after quitting or a crash — takes back the same seat.
abstract interface class ISeatStore {
  String? tokenFor(Uri server, String code);
  void remember(Uri server, String code, String token);
}
