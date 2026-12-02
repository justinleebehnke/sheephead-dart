import 'clock.interface.dart';
import 'feedback_desk.interface.dart';
import 'record_store.interface.dart';
import 'token_source.interface.dart';

class FeedbackDesk implements IFeedbackDesk {
  FeedbackDesk(this._store, this._ids, this._clock, {String? adminToken})
    : _adminToken = adminToken;

  final IRecordStore _store;
  final ITokenSource _ids;
  final IClock _clock;

  /// The maintainer's secret; with none set, reports can't be read here.
  final String? _adminToken;

  @override
  String? receive(Object? body) {
    if (body is! Map<String, Object?>) return null;
    final id = _ids.token();
    _store.add(id, {
      ...body,
      'id': id,
      'receivedAt': _clock.now().toUtc().toIso8601String(),
    });
    return id;
  }

  @override
  List<Map<String, Object?>>? reports(String token) {
    final admin = _adminToken;
    if (admin == null || admin.isEmpty || token != admin) return null;
    return _store.all();
  }
}
