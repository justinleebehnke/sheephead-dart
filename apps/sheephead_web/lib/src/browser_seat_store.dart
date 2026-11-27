import 'package:web/web.dart' as web;

import 'seat_store.interface.dart';

/// Remembers seats in the browser, so reloading the page takes back the
/// same seat.
class BrowserSeatStore implements ISeatStore {
  const BrowserSeatStore();

  @override
  String? tokenFor(String code) =>
      web.window.localStorage.getItem('sheephead.seat.$code');

  @override
  void remember(String code, String token) =>
      web.window.localStorage.setItem('sheephead.seat.$code', token);
}
