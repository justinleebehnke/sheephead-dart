import '../../card.dart';
import '../../command.dto.dart';
import '../../player_view.dto.dart';
import '../advisor.interface.dart';
import '../principles/equal_cards.interface.dart';
import 'deal_imaginer.interface.dart';
import 'hand_playout.interface.dart';
import 'hand_so_far_reader.interface.dart';
import 'playout_scorer.interface.dart';
import 'thinker.interface.dart';
import 'thought.dart';
import 'thought.interface.dart';
import 'thought_writer.interface.dart';

/// The factory of thoughts: decides what is worth comparing, and hands the
/// parts to a new [Thought].
class Thinker implements IThinker {
  const Thinker(
    this._hint,
    this._equal,
    this._reader,
    this._imaginer,
    this._playout,
    this._scorer,
    this._writer,
  );

  final IAdvisor _hint;
  final IEqualCards _equal;
  final IHandSoFarReader _reader;
  final IDealImaginer _imaginer;
  final IHandPlayout _playout;
  final IPlayoutScorer _scorer;
  final IThoughtWriter _writer;

  @override
  IThought? begin(PlayerViewDto view) {
    if (!view.isMyTurnToAct) return null;
    final so = _reader.read(view);
    final hint = _hint.advise(view)?.command;
    if (so == null || hint is! PlayCardCommandDto) return null;
    // The hint's own card stands for its equals.
    final cards = [hint.card];
    for (final card in so.legalCards) {
      if (!cards.any((c) => _areEqual(c, card, view))) cards.add(card);
    }
    if (cards.length < 2) return null;
    return Thought(so, cards, hint.card, _imaginer, _playout, _scorer, _writer);
  }

  bool _areEqual(Card a, Card b, PlayerViewDto view) =>
      a == b || _equal.equalTo(a, view).contains(b);
}
