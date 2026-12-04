import 'clock.interface.dart';
import 'record_store.interface.dart';
import 'sign_in_desk.interface.dart';
import 'sign_in_mailer.interface.dart';
import 'token_source.interface.dart';

/// Keeps sign-in codes and sessions as records in its store: a code when
/// mailed, a mark when used, a session when opened. What holds now is read
/// back from them, so sessions survive a restart.
class SignInDesk implements ISignInDesk {
  SignInDesk(this._store, this._tokens, this._clock, this._mailer) {
    for (final r in _store.all()) {
      _remember(r);
    }
  }

  final IRecordStore _store;
  final ITokenSource _tokens;
  final IClock _clock;
  final ISignInMailer _mailer;

  /// What the store holds, read once at start: each unused code with its
  /// record, and each session's email.
  final _codes = <String, Map<String, Object?>>{};
  final _sessions = <String, String>{};

  /// How long a link works.
  static const _linkLife = Duration(minutes: 15);
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  Future<bool> request(Object? email) async {
    if (email is! String) return false;
    final address = email.trim().toLowerCase();
    if (!_email.hasMatch(address)) return false;
    final code = _tokens.token();
    _keep(code, {'kind': 'code', 'code': code, 'email': address, 'at': _now()});
    return _mailer.sendSignInLink(address, code);
  }

  @override
  String? verify(String code) {
    final issued = _codes[code];
    if (issued == null) return null;
    _keep('$code-used', {'kind': 'used', 'code': code, 'at': _now()});
    final at = DateTime.parse(issued['at']! as String);
    if (_clock.now().toUtc().difference(at) > _linkLife) return null;
    final session = _tokens.token();
    _keep(session, {
      'kind': 'session',
      'session': session,
      'email': issued['email'],
      'at': _now(),
    });
    return session;
  }

  @override
  String? emailFor(String session) => _sessions[session];

  void _keep(String id, Map<String, Object?> record) {
    _store.add(id, record);
    _remember(record);
  }

  void _remember(Map<String, Object?> r) {
    switch (r) {
      case {'kind': 'code', 'code': final String code}:
        _codes[code] = r;
      case {'kind': 'used', 'code': final String code}:
        _codes.remove(code);
      case {
        'kind': 'session',
        'session': final String s,
        'email': final String e,
      }:
        _sessions[s] = e;
    }
  }

  String _now() => _clock.now().toUtc().toIso8601String();
}
