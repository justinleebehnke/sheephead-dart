/// The device's clipboard.
abstract interface class IClipboard {
  Future<void> copy(String text);
}
