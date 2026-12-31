import 'opened_session.dto.dart';
import 'who_am_i.dto.dart';

/// The server's sign-in calls.
abstract interface class IAccount {
  /// Asks the server to mail a sign-in link; false if it would not.
  Future<bool> requestLink(String email);

  /// The session a link's [code] opens, if any. A code works once.
  Future<OpenedSessionDto> verify(String code);

  /// Whose [session] this is, if the server could be asked.
  Future<WhoAmIDto> whoAmI(String session);

  /// Gives [session]'s player the name [name]; false if refused or the
  /// server could not be asked.
  Future<bool> chooseName(String session, String name);
}
