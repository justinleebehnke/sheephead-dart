/// Keeps finished (and abandoned) games for study, and hands them to the
/// maintainer.
abstract interface class IGameArchive {
  void archive(Map<String, Object?> game);

  /// Every archived game, if [token] is the maintainer's; otherwise null.
  List<Map<String, Object?>>? games(String token);
}
