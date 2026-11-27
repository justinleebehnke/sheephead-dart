import 'table_store.interface.dart';

/// Keeps nothing: tables live only as long as the process.
class NoTableStore implements ITableStore {
  const NoTableStore();

  @override
  void save(String code, Map<String, Object?> record) {}

  @override
  List<Map<String, Object?>> loadAll() => const [];

  @override
  void delete(String code) {}
}
