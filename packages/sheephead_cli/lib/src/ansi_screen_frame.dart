import 'screen_frame.interface.dart';

const _clearScreen = '\x1B[2J\x1B[H';
const _footer = '(type ? for a hint)';

/// Paints each screen over the last one in an 80-column ANSI terminal.
class AnsiScreenFrame implements IScreenFrame {
  @override
  String render({required String content, String? error}) {
    final message = error == null ? '' : '\n\n$error';
    return '$_clearScreen$content$message\n\n$_footer\n';
  }
}
