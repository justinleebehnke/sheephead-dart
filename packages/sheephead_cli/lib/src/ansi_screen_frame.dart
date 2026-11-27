import 'screen_frame.interface.dart';

const _clearScreen = '\x1B[2J\x1B[H';

/// Paints each screen over the last one in an 80-column ANSI terminal.
class AnsiScreenFrame implements IScreenFrame {
  AnsiScreenFrame({String? note})
    : _footer = note == null
          ? '(type ? for a hint)'
          : '$note · (type ? for a hint)';

  final String _footer;

  @override
  String render({required String content, String? error}) {
    final message = error == null ? '' : '\n\n$error';
    return '$_clearScreen$content$message\n\n$_footer\n';
  }
}
