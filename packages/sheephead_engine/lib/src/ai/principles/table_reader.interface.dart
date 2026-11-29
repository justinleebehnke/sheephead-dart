import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import 'table_read.dto.dart';

abstract interface class ITableReader {
  /// What the viewer of [view] knows, in the trick-play [phase].
  TableReadDto read(PlayerViewDto view, TrickPlayPhaseViewDto phase);
}
