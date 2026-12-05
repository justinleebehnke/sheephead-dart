import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'clock.interface.dart';
import 'record_store.interface.dart';
import 'scenario_answer.dto.dart';
import 'scenario_desk.interface.dart';

/// Scenarios are known by seed and decision, across every file uploaded.
/// The next one for a player is the one, of those they have not answered
/// and found against the newest AI uploaded, with the fewest answers so
/// far, so answers spread over them all.
class ScenarioDesk implements IScenarioDesk {
  ScenarioDesk(
    this._files,
    this._answers,
    this._clock,
    this._codec, {
    String? adminToken,
  }) : _adminToken = adminToken;

  final IRecordStore _files;
  final IRecordStore _answers;
  final IClock _clock;
  final IScenarioCodec _codec;

  /// The maintainer's secret; with none set, nobody can upload or read.
  final String? _adminToken;

  /// `ai`: the AI's choice is better; `mine`: the player's is; `unsure`:
  /// can't tell; `agree`: they chose as the AI did. `luck` and `wrong` are
  /// the first wording's, kept for answers already given.
  static const _opinions = {'ai', 'mine', 'unsure', 'agree', 'luck', 'wrong'};

  @override
  bool upload(String token, Object? json) {
    if (!_isAdmin(token)) return false;
    final file = _codec.decodeFile(json);
    if (file == null) return false;
    _files.add(_clock.now().toUtc().toIso8601String(), {
      ..._codec.encodeFile(file),
      'uploadedAt': _clock.now().toUtc().toIso8601String(),
    });
    return true;
  }

  @override
  ScenarioDto? next(String email) {
    final counts = <String, int>{};
    final mine = <String>{};
    for (final a in _answers.all()) {
      final key = '${a['seed']}-${a['decision']}';
      counts[key] = (counts[key] ?? 0) + 1;
      if (a['email'] == email) mine.add(key);
    }
    ScenarioDto? best;
    var fewest = 0;
    final newest = _newestAi();
    for (final (version, s) in _scenarios()) {
      if (version != newest) continue;
      final key = _key(s.seed, s.decision);
      if (mine.contains(key)) continue;
      final n = counts[key] ?? 0;
      if (best == null || n < fewest) {
        best = s;
        fewest = n;
      }
    }
    return best;
  }

  @override
  ScenarioDto? answer(String email, ScenarioAnswerDto answer) {
    if (!_opinions.contains(answer.opinion)) return null;
    final found = _scenarios()
        .where((e) => e.$2.seed == answer.seed)
        .where((e) => e.$2.decision == answer.decision)
        .firstOrNull;
    if (found == null) return null;
    final all = _answers.all();
    final earlier = all
        .where(
          (a) =>
              a['email'] == email &&
              a['seed'] == answer.seed &&
              a['decision'] == answer.decision,
        )
        .length;
    final (version, scenario) = found;
    // Kept by scenario and count, never by email: the id names a file.
    _answers.add('${_key(answer.seed, answer.decision)}-${all.length}', {
      'email': email,
      'seed': answer.seed,
      'decision': answer.decision,
      'aiVersion': version,
      if (scenario.lookAhead case final verdict?) 'lookAhead': verdict.name,
      'choice': answer.choice,
      'opinion': answer.opinion,
      'note': answer.note,
      'revision': earlier,
      'at': _clock.now().toUtc().toIso8601String(),
    });
    return scenario;
  }

  @override
  List<MyScenarioAnswerDto> mine(String email) {
    final scenarios = {
      for (final (_, s) in _scenarios()) _key(s.seed, s.decision): s,
    };
    final seen = <String>{};
    return [
      for (final a in _answers.all().reversed)
        if (a case {
          'email': final String e,
          'seed': final int seed,
          'decision': final int decision,
          'choice': final Map<String, Object?> choice,
          'opinion': final String opinion,
          'at': final String at,
        } when e == email && seen.add(_key(seed, decision)))
          if (scenarios[_key(seed, decision)] case final scenario?)
            MyScenarioAnswerDto(
              scenario: scenario,
              answer: ScenarioAnswerDto(
                seed: seed,
                decision: decision,
                choice: choice,
                opinion: opinion,
                note: a['note'] is String ? a['note'] as String : '',
              ),
              at: at,
            ),
    ];
  }

  @override
  List<Map<String, Object?>>? answers(String token) =>
      _isAdmin(token) ? _answers.all() : null;

  /// Every scenario uploaded, with the AI it was found against; a scenario
  /// in more than one file counts once, from the latest.
  List<(String, ScenarioDto)> _scenarios() {
    final byKey = <String, (String, ScenarioDto)>{};
    for (final record in _files.all()) {
      final file = _codec.decodeFile(record);
      if (file == null) continue;
      for (final s in file.scenarios) {
        byKey[_key(s.seed, s.decision)] = (file.aiVersion, s);
      }
    }
    return byKey.values.toList();
  }

  /// The AI of the latest file uploaded: only its scenarios are given
  /// out, so an older AI's stop once a newer AI's are in.
  String? _newestAi() {
    String? newest;
    for (final record in _files.all()) {
      newest = _codec.decodeFile(record)?.aiVersion ?? newest;
    }
    return newest;
  }

  String _key(int seed, int decision) => '$seed-$decision';

  bool _isAdmin(String token) {
    final admin = _adminToken;
    return admin != null && admin.isNotEmpty && token == admin;
  }
}
