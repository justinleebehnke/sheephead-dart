import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'table_journal.interface.dart';
import 'table_store.interface.dart';

/// The single owner of one table's record. The record is
/// `{code, request, seats: [{seat, name, token}], commands: [{seat, command}]}`
/// and is saved whole after every change.
class TableJournal implements ITableJournal {
  TableJournal(this._store, this._codec, Map<String, Object?> record)
    : _code = record['code']! as String,
      _request = record['request'],
      _seats = [...?(record['seats'] as List?)],
      _commands = [...?(record['commands'] as List?)],
      _isArchived = record['archived'] == true;

  final ITableStore _store;
  final IProtocolCodec _codec;
  final String _code;
  final Object? _request;
  final List<Object?> _seats;
  final List<Object?> _commands;
  bool _isArchived;

  @override
  void recordJoin(int seat, String name, String token) {
    _seats.add({'seat': seat, 'name': name, 'token': token});
    _save();
  }

  @override
  void recordCommand(int seat, CommandDto command) {
    _commands.add({'seat': seat, 'command': _codec.encodeCommand(command)});
    _save();
  }

  @override
  void recordAi(int seat, AiKind kind) {
    _commands.add({'seat': seat, 'ai': kind.name});
    _save();
  }

  @override
  void recordAutopilot(int seat, {required bool isOn}) {
    _commands.add({'seat': seat, 'autopilot': isOn});
    _save();
  }

  @override
  void discard() => _store.delete(_code);

  @override
  Map<String, Object?> get forStudy => {
    'code': _code,
    'request': _request,
    'seats': [
      for (final seat in _seats.cast<Map<Object?, Object?>>())
        {'seat': seat['seat'], 'name': seat['name']},
    ],
  };

  @override
  bool get isArchived => _isArchived;

  @override
  void markArchived() {
    _isArchived = true;
    _save();
  }

  void _save() => _store.save(_code, {
    'code': _code,
    'request': _request,
    'seats': _seats,
    'commands': _commands,
    if (_isArchived) 'archived': true,
  });
}
