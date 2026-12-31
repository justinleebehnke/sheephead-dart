import 'package:flutter/foundation.dart';

import 'account.interface.dart';
import 'account_keeper.interface.dart';
import 'settings_store.interface.dart';
import 'sign_in_outcome.dart';

/// Keeps the player's session on the device and knows whose it is.
class AccountKeeper implements IAccountKeeper {
  AccountKeeper(this._account, this._session);

  final IAccount _account;

  /// The session token; empty when signed out.
  final ISettingsStore _session;

  final _email = ValueNotifier<String?>(null);
  final _name = ValueNotifier<String?>(null);

  @override
  ValueListenable<String?> get email => _email;

  @override
  ValueListenable<String?> get name => _name;

  @override
  Future<bool> chooseName(String name) async {
    final session = this.session;
    if (session == null || !await _account.chooseName(session, name)) {
      return false;
    }
    _name.value = name.trim();
    return true;
  }

  /// The code in a sign-in link, also when an email scanner has wrapped the
  /// link in one of its own.
  static final _code = RegExp('signIn(?:=|%3D)([0-9A-Za-z]+)');

  /// Signs in with the kept session, if any.
  Future<void> start() async {
    final session = _session.load() ?? '';
    if (session.isEmpty) return;
    final answer = await _account.whoAmI(session);
    // Signed in or out meanwhile: this answer is about an older session.
    if (_session.load() != session) return;
    _name.value = answer.name;
    _email.value = answer.email;
    if (answer.isReached && answer.email == null) _session.save('');
  }

  @override
  Future<SignInOutcome> follow(String text) async {
    final code = _code.firstMatch(text)?.group(1);
    if (code == null) return SignInOutcome.notALink;
    final opened = await _account.verify(code);
    if (!opened.isReached) return SignInOutcome.unreachable;
    final session = opened.session;
    if (session == null) return SignInOutcome.refused;
    _session.save(session);
    await start();
    return SignInOutcome.signedIn;
  }

  @override
  String? get session => _email.value == null ? null : _session.load();

  @override
  Future<bool> requestLink(String email) => _account.requestLink(email.trim());

  @override
  void signOut() {
    _session.save('');
    _name.value = null;
    _email.value = null;
  }
}
