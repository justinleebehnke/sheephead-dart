import 'record_store.interface.dart';

/// Keeps records only while the server runs: for a server with no data
/// directory, such as in tests.
class MemoryRecordStore implements IRecordStore {
  final _reports = <Map<String, Object?>>[];

  @override
  void add(String id, Map<String, Object?> record) => _reports.add(record);

  @override
  List<Map<String, Object?>> all() => List.unmodifiable(_reports);
}
