import 'package:web/web.dart' as web;

import 'settings_store.interface.dart';

/// Remembers settings in the browser between visits, under [key].
class BrowserSettingsStore implements ISettingsStore {
  const BrowserSettingsStore(this.key);

  final String key;

  @override
  String? load() => web.window.localStorage.getItem(key);

  @override
  void save(String json) => web.window.localStorage.setItem(key, json);
}
