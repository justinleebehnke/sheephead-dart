import 'dart:convert';

import 'handover.interface.dart';
import 'learner_merge.interface.dart';
import 'settings_store.interface.dart';

/// Carries what was kept in the link's fragment, the part a browser never
/// sends to a server: it holds the player's session.
class Handover implements IHandover {
  const Handover(this._newHome, this._learners, this._settings);

  final Uri _newHome;
  final ILearnerMerge _learners;

  /// What the new address keeps under a key.
  final ISettingsStore Function(String key) _settings;

  static const _mark = 'moved=';
  static const _ours = 'sheephead.';
  static const _learnersKey = 'sheephead.learners';

  /// Set once things have moved in, so an old link opened later doesn't
  /// bring back a sign-in the player has since signed out of.
  static const _movedInKey = 'sheephead.movedIn';

  @override
  Uri leave(Uri link, Map<String, String> kept) => _newHome.replace(
    path: '/',
    query: link.hasQuery ? link.query : null,
    fragment: '$_mark${base64Url.encode(utf8.encode(jsonEncode(kept)))}',
  );

  @override
  Uri arrive(Uri link) {
    if (!link.fragment.startsWith(_mark)) return link;
    final movedIn = _settings(_movedInKey);
    final carried = _read(link.fragment.substring(_mark.length));
    if (movedIn.load() == null && carried != null) {
      for (final MapEntry(:key, :value) in carried.entries) {
        if (key.startsWith(_ours) && value is String) _takeIn(key, value);
      }
      movedIn.save('yes');
    }
    return link.removeFragment();
  }

  void _takeIn(String key, String value) {
    final store = _settings(key);
    final here = store.load() ?? '';
    if (here.isEmpty) {
      store.save(value);
    } else if (key == _learnersKey) {
      final both = (_object(here), _object(value));
      if (both case (final mine?, final theirs?)) {
        store.save(jsonEncode(_learners.merge(mine, theirs)));
      }
    }
  }

  Map<String, Object?>? _read(String carried) {
    try {
      return _object(utf8.decode(base64Url.decode(Uri.decodeFull(carried))));
    } on FormatException {
      return null;
    }
  }

  Map<String, Object?>? _object(String json) {
    try {
      final value = jsonDecode(json);
      return value is Map<String, Object?> ? value : null;
    } on FormatException {
      return null;
    }
  }
}
