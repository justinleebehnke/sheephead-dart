/// Keeps the player's table settings on their device, as JSON.
abstract interface class ISettingsStore {
  String? load();
  void save(String json);
}
