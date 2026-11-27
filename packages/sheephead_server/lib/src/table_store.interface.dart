/// Where tables are kept so they outlive the server process. A record is
/// plain JSON data, saved whole each time.
abstract interface class ITableStore {
  void save(String code, Map<String, Object?> record);

  /// Every record saved and not deleted. Unreadable records are skipped.
  List<Map<String, Object?>> loadAll();

  void delete(String code);
}
