import 'dart:math';

import '../../card.dart';
import '../advice.dto.dart';
import 'deal_imaginer.interface.dart';
import 'hand_playout.interface.dart';
import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';
import 'playout_scorer.interface.dart';
import 'thought.interface.dart';
import 'thought_result.dto.dart';
import 'thought_writer.interface.dart';

/// Every card is played through the same imagined deals, so the luck of
/// those deals cancels out between them. Only finished deals count.
class Thought implements IThought {
  Thought(
    this._so,
    this._cards,
    this._hinted,
    this._imaginer,
    this._playout,
    this._scorer,
    this._writer,
  );

  final HandSoFarDto _so;

  /// The cards worth telling apart: one of each group of equals.
  final List<Card> _cards;

  /// The one of [_cards] the hint would play.
  final Card _hinted;
  final IDealImaginer _imaginer;
  final IHandPlayout _playout;
  final IPlayoutScorer _scorer;
  final IThoughtWriter _writer;

  ImaginedDealDto? _deal;
  var _scores = <double>[];

  /// For every finished deal, what each card scored.
  final _finished = <List<double>>[];

  /// Splits endings that pay the same: more card points is a little better.
  static const _cardPointWorth = 0.01;

  /// A lead under this many standard errors is too close to call.
  static const _sureLead = 2;

  /// Below this many deals nothing is sure.
  static const _fewestDeals = 10;

  @override
  int get dealsTried => _finished.length;

  @override
  void step() {
    final deal = _deal ??= _imaginer.imagine(_so);
    if (deal == null) return;
    final tricks = _playout.play(_so, deal, _cards[_scores.length]);
    final score = _scorer.score(_so, deal, tricks);
    _scores.add(score.points + _cardPointWorth * score.cardPoints);
    if (_scores.length < _cards.length) return;
    _finished.add(_scores);
    _scores = [];
    _deal = null;
  }

  @override
  AdviceDto? get advice {
    if (_finished.isEmpty) return null;
    final order = [for (var i = 0; i < _cards.length; i++) i]
      ..sort((a, b) => _mean(b).compareTo(_mean(a)));
    final best = order.first;
    final hinted = _cards.indexOf(_hinted);
    final rival = best == hinted ? order[1] : hinted;
    final leads = [for (final s in _finished) s[best] - s[rival]];
    final lead = leads.reduce((a, b) => a + b) / leads.length;
    return _writer.write(
      _so.players.first,
      ThoughtResultDto(
        best: _cards[best],
        deals: _finished.length,
        rival: _cards[rival],
        pointsAhead: lead,
        isClose:
            leads.length < _fewestDeals || lead < _sureLead * _error(leads),
      ),
      isHint: best == hinted,
    );
  }

  double _mean(int card) =>
      _finished.fold(0.0, (sum, s) => sum + s[card]) / _finished.length;

  double _error(List<double> leads) {
    final mean = leads.reduce((a, b) => a + b) / leads.length;
    final squares = leads.fold(0.0, (s, x) => s + (x - mean) * (x - mean));
    return sqrt(squares / (leads.length - 1) / leads.length);
  }
}
