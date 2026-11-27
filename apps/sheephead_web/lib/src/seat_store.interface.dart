abstract interface class ISeatStore {
  String? tokenFor(String code);
  void remember(String code, String token);
}
