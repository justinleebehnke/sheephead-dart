/// Keeps records that outlive the server: players' feedback reports, and
/// archived games. Each is plain JSON, kept whole under its id.
abstract interface class IRecordStore {
  void add(String id, Map<String, Object?> record);

  /// Every record, oldest first.
  List<Map<String, Object?>> all();
}
