import 'package:flutter/foundation.dart';

import 'sign_in_outcome.dart';

/// Who is signed in on this device.
abstract interface class IAccountKeeper {
  /// The signed-in player's email, or null.
  ValueListenable<String?> get email;

  /// The name the signed-in player chose, or null if none yet.
  ValueListenable<String?> get name;

  /// Gives the signed-in player the name [name]; false if refused.
  Future<bool> chooseName(String name);

  /// The signed-in player's session, for the server; null when signed out.
  String? get session;

  /// Mails a sign-in link to [email]; false if it could not be sent.
  Future<bool> requestLink(String email);

  /// Signs in with the sign-in link found in [text], using the link up.
  Future<SignInOutcome> follow(String text);

  void signOut();
}
