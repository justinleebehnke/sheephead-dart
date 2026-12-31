import 'package:web/web.dart' as web;

import 'phone.dart';

/// The browser page the app runs in: its address and what it keeps.
class BrowserPage {
  const BrowserPage();

  /// Everything the app keeps at this address, by key.
  Map<String, String> get kept {
    final storage = web.window.localStorage;
    return {
      for (var i = 0; i < storage.length; i++)
        if (storage.key(i) case final key? when key.startsWith('sheephead.'))
          key: storage.getItem(key) ?? '',
    };
  }

  /// The phone this is on, unless the app was opened from its home screen.
  Phone? get phoneWithoutShortcut => isFromHomeScreen ? null : phone;

  /// The phone this is on, if any.
  Phone? get phone {
    final browser = web.window.navigator;
    return phoneOf(browser.userAgent, touchPoints: browser.maxTouchPoints);
  }

  /// Whether the app was opened from its home screen shortcut.
  bool get isFromHomeScreen =>
      web.window.matchMedia('(display-mode: standalone)').matches;

  /// Leaves for [address]. The old page drops out of the history, so Back
  /// doesn't return to it.
  void goTo(Uri address) => web.window.location.replace(address.toString());

  /// Shows [link] in the address bar without loading it.
  void showAddress(Uri link) =>
      web.window.history.replaceState(null, '', link.toString());
}
