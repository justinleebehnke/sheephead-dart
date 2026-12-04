import 'package:flutter/services.dart';

import 'clipboard.interface.dart';

/// Copies through Flutter's system clipboard.
class SystemClipboard implements IClipboard {
  const SystemClipboard();

  @override
  Future<void> copy(String text) =>
      Clipboard.setData(ClipboardData(text: text));
}
