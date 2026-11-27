import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
final _hands = HandEvaluator(GameConfig.spitzer4());

PlaySituationDto _situation({
  String hand = 'QC 8D AC 10C 9S',
  bool isLeading = false,
  bool isLastToPlay = false,
  bool isOnPickingSide = false,
  bool isTeammateWinning = false,
  int trickPoints = 0,
  String winning = '',
}) => PlaySituationDto(
  hand: cards(hand),
  legalCards: cards(hand),
  isLeading: isLeading,
  isLastToPlay: isLastToPlay,
  isOnPickingSide: isOnPickingSide,
  isTeammateWinning: isTeammateWinning,
  trickPoints: trickPoints,
  winningCards: cards(winning),
);

void main() {
  group('LeadTrumpRule', () {
    final rule = LeadTrumpRule(_trump, _hands);
    final leading = _situation(isLeading: true, isOnPickingSide: true);

    test('likes a trump lead from the picking side', () {
      expect(rule.judge(leading, card('8D'))!.score, 33);
    });

    test('likes a top trump lead more', () {
      expect(rule.judge(leading, card('QC'))!.score, 39);
    });

    test('explains itself', () {
      expect(rule.judge(leading, card('QC'))!.reason, contains('leads trump'));
    });

    test('has no opinion on a fail lead', () {
      expect(rule.judge(leading, card('AC')), isNull);
    });

    test('has no opinion for a defender', () {
      expect(rule.judge(_situation(isLeading: true), card('QC')), isNull);
    });

    test('has no opinion when following', () {
      expect(rule.judge(_situation(isOnPickingSide: true), card('QC')), isNull);
    });
  });

  group('LeadFailRule', () {
    const rule = LeadFailRule(_trump);
    final leading = _situation(isLeading: true);

    test('likes a fail ace best', () {
      final opinion = rule.judge(leading, card('AC'))!;
      expect(opinion.score, 40);
      expect(opinion.reason, contains('ace'));
    });

    test('likes a worthless fail card next', () {
      expect(rule.judge(leading, card('9S'))!.score, 30);
    });

    test('is wary of leading a bare ten', () {
      expect(rule.judge(leading, card('10C'))!.score, 20);
    });

    test('has no opinion on a trump lead', () {
      expect(rule.judge(leading, card('QC')), isNull);
    });

    test('has no opinion for the picking side', () {
      final picker = _situation(isLeading: true, isOnPickingSide: true);
      expect(rule.judge(picker, card('AC')), isNull);
    });

    test('has no opinion when following', () {
      expect(rule.judge(_situation(), card('AC')), isNull);
    });
  });

  group('SchmearRule', () {
    final rule = SchmearRule(_trump, _hands);

    test('has no opinion unless a teammate is winning', () {
      expect(rule.judge(_situation(), card('AC')), isNull);
    });

    test('values the points a card adds', () {
      final situation = _situation(isTeammateWinning: true);
      expect(rule.judge(situation, card('AC'))!.score, 11);
      expect(rule.judge(situation, card('9S'))!.score, 0);
    });

    test('doubles down when playing last, the trick being safe', () {
      final situation = _situation(isTeammateWinning: true, isLastToPlay: true);
      expect(rule.judge(situation, card('10C'))!.score, 20);
    });

    test('will not spend a strong trump on a teammate\'s trick', () {
      final situation = _situation(isTeammateWinning: true);
      expect(rule.judge(situation, card('QC'))!.score, 3 - 12);
      expect(rule.judge(situation, card('8D'))!.score, -4);
    });

    test('says to add points, or to hold back when the card has none', () {
      final situation = _situation(isTeammateWinning: true);
      expect(rule.judge(situation, card('AC'))!.reason, contains('add points'));
      expect(rule.judge(situation, card('9S'))!.reason, contains('keep'));
    });
  });

  group('TakeTrickRule', () {
    final rule = TakeTrickRule(_trump, _hands);

    test('has no opinion on a card that cannot win', () {
      final situation = _situation(winning: 'QC');
      expect(rule.judge(situation, card('9S')), isNull);
    });

    test('has no opinion when leading', () {
      final situation = _situation(isLeading: true, winning: 'QC');
      expect(rule.judge(situation, card('QC')), isNull);
    });

    test('has no opinion when a teammate already has the trick', () {
      final situation = _situation(isTeammateWinning: true, winning: 'QC');
      expect(rule.judge(situation, card('QC')), isNull);
    });

    test('playing last, takes the trick as cheaply as possible', () {
      final situation = _situation(
        isLastToPlay: true,
        trickPoints: 10,
        winning: 'QC 8D',
      );
      // 20 + points gained − (trump rank + strength)
      expect(rule.judge(situation, card('8D'))!.score, 20 + 10 - (0 + 1));
      expect(rule.judge(situation, card('QC'))!.score, 20 + 13 - (13 + 3));
      expect(rule.judge(situation, card('8D'))!.reason, contains('cheapest'));
    });

    test('with players still to come, takes it firmly', () {
      final situation = _situation(trickPoints: 10, winning: 'QC 8D');
      expect(rule.judge(situation, card('QC'))!.score, 20 + 13 + 8);
      expect(rule.judge(situation, card('8D'))!.score, 20 + 10 + 0);
      expect(rule.judge(situation, card('QC'))!.reason, contains('Take'));
    });

    test('a winning fail ace counts its own points', () {
      final situation = _situation(
        isLastToPlay: true,
        trickPoints: 4,
        winning: 'AC',
      );
      expect(rule.judge(situation, card('AC'))!.score, 20 + 15 - (-1 + 1));
    });
  });

  group('DuckRule', () {
    final rule = DuckRule(_trump, _hands);

    test('prefers to lose a worthless card', () {
      final situation = _situation();
      expect(rule.judge(situation, card('9S'))!.score, 0);
      expect(rule.judge(situation, card('10C'))!.score, -10);
    });

    test('would rather not waste trump either', () {
      expect(rule.judge(_situation(), card('QC'))!.score, -3 - 6);
    });

    test('explains itself', () {
      expect(rule.judge(_situation(), card('9S'))!.reason, contains('cannot'));
    });

    test('has no opinion on a card that wins', () {
      expect(rule.judge(_situation(winning: 'QC'), card('QC')), isNull);
    });

    test('has no opinion when leading', () {
      expect(rule.judge(_situation(isLeading: true), card('9S')), isNull);
    });

    test('has no opinion when a teammate is winning', () {
      final situation = _situation(isTeammateWinning: true);
      expect(rule.judge(situation, card('9S')), isNull);
    });
  });

  group('KeepStopperRule', () {
    const rule = KeepStopperRule(_trump, worthTaking: 10);

    test('holds back a defender\'s best trump from a cheap trick', () {
      final opinion = rule.judge(_situation(trickPoints: 9), card('QC'))!;
      expect(opinion.score, -15);
      expect(opinion.reason, contains('stopper'));
    });

    test('lets it go for a trick worth taking', () {
      expect(rule.judge(_situation(trickPoints: 10), card('QC')), isNull);
    });

    test('only guards the best trump, not a lesser one', () {
      expect(rule.judge(_situation(trickPoints: 0), card('8D')), isNull);
    });

    test('has no opinion on fail', () {
      expect(rule.judge(_situation(trickPoints: 0), card('AC')), isNull);
    });

    test('does not guard a lone trump', () {
      final situation = _situation(hand: 'QC AC 9S');
      expect(rule.judge(situation, card('QC')), isNull);
    });

    test('has no opinion for the picking side', () {
      final situation = _situation(isOnPickingSide: true);
      expect(rule.judge(situation, card('QC')), isNull);
    });

    test('has no opinion when leading', () {
      final situation = _situation(isLeading: true);
      expect(rule.judge(situation, card('QC')), isNull);
    });
  });
}
