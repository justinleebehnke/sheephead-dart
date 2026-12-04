import 'package:flutter/foundation.dart';

import 'account.interface.dart';
import 'account_keeper.interface.dart';
import 'settings_store.interface.dart';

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

  /// Follows a sign-in link's [code], if any, then signs in with the kept
  /// session. True if the link signed the player in.
  Future<bool> start(String? code) async {
    final opened = code == null ? null : await _account.verify(code);
    if (opened != null) _session.save(opened);
    final session = _session.load() ?? '';
    if (session.isNotEmpty) {
      final answer = await _account.whoAmI(session);
      _name.value = answer.name;
      _email.value = answer.email;
      if (answer.isReached && answer.email == null) _session.save('');
    }
    return opened != null;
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
