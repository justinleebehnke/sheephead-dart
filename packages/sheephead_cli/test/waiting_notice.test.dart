import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

SeatedPlayer _opponent(int id, {bool isToAct = false}) => SeatedPlayer(
  id: PlayerId(id),
  seat: RelativeSeat.left,
  isPassed: false,
  isDealer: false,
  isPicker: false,
  isGoingAlone: false,
  isToAct: isToAct,
);

PlayerViewDto _view({int? toAct, bool isMyTurn = false}) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: [
    for (var id = 1; id < 4; id++) _opponent(id, isToAct: id == toAct),
  ],
  isMyTurnToAct: isMyTurn,
  phase: const PickPhaseViewDto(),
);

TableSeatDto _seat(
  int seat,
  TableSeatKind kind, {
  String name = '',
  bool isConnected = false,
}) =>
    TableSeatDto(seat: seat, kind: kind, name: name, isConnected: isConnected);

void main() {
  const notice = WaitingNotice();

  test('says nothing when it is the viewer\'s turn', () {
    expect(notice.describe(_view(isMyTurn: true), const []), isNull);
  });

  test('says nothing at a table without seat information', () {
    expect(notice.describe(_view(toAct: 2), const []), isNull);
  });

  test('names a connected player being waited for', () {
    // Given
    final seats = [
      _seat(2, TableSeatKind.human, name: 'Bob', isConnected: true),
    ];

    // When
    final text = notice.describe(_view(toAct: 2), seats);

    // Then
    expect(text, 'Waiting for Bob (Player 2)…');
  });

  test('offers a computer for an empty seat', () {
    // Given
    final seats = [_seat(3, TableSeatKind.open)];

    // When
    final text = notice.describe(_view(toAct: 3), seats);

    // Then
    expect(text, contains('Player 3 — nobody has joined that seat'));
    expect(text, contains('/ai 3'));
  });

  test('offers a computer for a disconnected player', () {
    // Given
    final seats = [_seat(1, TableSeatKind.human, name: 'Carol')];

    // When
    final text = notice.describe(_view(toAct: 1), seats);

    // Then
    expect(text, contains('Carol (Player 1) is disconnected'));
    expect(text, contains('/ai 1'));
  });

  test('says nothing while a computer player is thinking', () {
    final seats = [
      _seat(1, TableSeatKind.ai, name: 'rules', isConnected: true),
    ];
    expect(notice.describe(_view(toAct: 1), seats), isNull);
  });
}
