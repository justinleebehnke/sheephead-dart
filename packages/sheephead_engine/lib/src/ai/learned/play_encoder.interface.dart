import '../../card.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import '../principles/table_read.dto.dart';

/// Turns a card-play decision into the features a trained network reads.
abstract interface class IPlayEncoder {
  List<double> encode(
    PlayerViewDto view,
    TrickPlayPhaseViewDto phase,
    TableReadDto read,
  );

  /// The output slot that scores [card].
  int indexOf(Card card);
}
