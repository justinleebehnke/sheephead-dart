import 'game_archive.interface.dart';

/// Keeps no games: for tables built where nothing is archived.
class NoGameArchive implements IGameArchive {
  const NoGameArchive();

  @override
  void archive(Map<String, Object?> game) {}

  @override
  List<Map<String, Object?>>? games(String token) => null;
}
