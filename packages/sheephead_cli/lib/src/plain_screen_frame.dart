import 'screen_frame.interface.dart';

/// Every screen ends with this line, so a reader of the raw output can tell
/// where one screen stops and the next begins.
const plainScreenSeparator = '=====';

/// Prints each screen below the last, with no escape codes: stable text for
/// logs, pipes and test drivers.
class PlainScreenFrame implements IScreenFrame {
  PlainScreenFrame({String? note}) : _note = note == null ? '' : '$note\n';

  final String _note;

  @override
  String render({required String content, String? error}) {
    final message = error == null ? '' : '\n\n! $error';
    return '$content$message\n$_note$plainScreenSeparator\n';
  }
}
