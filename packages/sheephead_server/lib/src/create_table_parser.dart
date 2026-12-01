import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'create_table_request.dto.dart';

sealed class ParsedTableRequest {
  const ParsedTableRequest();
}

final class ValidTableRequest extends ParsedTableRequest {
  const ValidTableRequest(this.request);
  final CreateTableRequestDto request;
}

final class InvalidTableRequest extends ParsedTableRequest {
  const InvalidTableRequest(this.message);
  final String message;
}

/// A test hook was asked for on a server not in test mode.
final class ForbiddenTableRequest extends ParsedTableRequest {
  const ForbiddenTableRequest(this.message);
  final String message;
}

abstract interface class ICreateTableParser {
  ParsedTableRequest parse(Object? body, {required bool testMode});
}

class CreateTableParser implements ICreateTableParser {
  const CreateTableParser(this._codec);

  final IProtocolCodec _codec;

  @override
  ParsedTableRequest parse(Object? body, {required bool testMode}) {
    if (body is! Map<String, Object?>) {
      return const InvalidTableRequest('The body must be a JSON object.');
    }
    if (!testMode && (body.containsKey('seed') || body.containsKey('deal'))) {
      return const ForbiddenTableRequest(
        'seed and deal are test hooks; this server is not in test mode.',
      );
    }

    final rounds = body['rounds'] ?? 4;
    if (rounds is! int || rounds < 1) {
      return const InvalidTableRequest(
        'rounds must be a whole number above 0.',
      );
    }
    final seed = body['seed'];
    if (seed != null && seed is! int) {
      return const InvalidTableRequest('seed must be a whole number.');
    }

    final gameEndName = body['gameEnd'] ?? GameEndRule.endOnSchedule.name;
    final gameEnd = GameEndRule.values
        .where((r) => r.name == gameEndName)
        .firstOrNull;
    if (gameEnd == null) {
      return InvalidTableRequest(
        'gameEnd must be one of '
        '${GameEndRule.values.map((r) => r.name).join(', ')}.',
      );
    }

    final allPassName = body['allPass'] ?? AllPassRule.doubles.name;
    final allPass = AllPassRule.values
        .where((r) => r.name == allPassName)
        .firstOrNull;
    if (allPass == null) {
      return InvalidTableRequest(
        'allPass must be one of '
        '${AllPassRule.values.map((r) => r.name).join(', ')}.',
      );
    }
    final partnerOdds = body['partnerOdds'] ?? false;
    if (partnerOdds is! bool) {
      return const InvalidTableRequest('partnerOdds must be true or false.');
    }
    final tricklessWin = body['leasterTricklessWin'] ?? false;
    if (tricklessWin is! bool) {
      return const InvalidTableRequest(
        'leasterTricklessWin must be true or false.',
      );
    }

    final cutDoubles = body['cutDoubles'] ?? true;
    if (cutDoubles is! bool) {
      return const InvalidTableRequest('cutDoubles must be true or false.');
    }
    final tiedHandDoubles = body['tiedHandDoubles'] ?? true;
    if (tiedHandDoubles is! bool) {
      return const InvalidTableRequest(
        'tiedHandDoubles must be true or false.',
      );
    }

    final autoLastTrick = body['autoLastTrick'] ?? true;
    if (autoLastTrick is! bool) {
      return const InvalidTableRequest('autoLastTrick must be true or false.');
    }
    final autoLayDown = body['autoLayDown'] ?? true;
    if (autoLayDown is! bool) {
      return const InvalidTableRequest('autoLayDown must be true or false.');
    }

    final allowObservers = body['allowObservers'] ?? false;
    if (allowObservers is! bool) {
      return const InvalidTableRequest('allowObservers must be true or false.');
    }

    final faceUp = body['faceUp'] ?? false;
    if (faceUp is! bool) {
      return const InvalidTableRequest('faceUp must be true or false.');
    }

    final turnSeconds = body['turnSeconds'] ?? 0;
    if (turnSeconds is! int || turnSeconds < 0 || turnSeconds > 600) {
      return const InvalidTableRequest(
        'turnSeconds must be a whole number from 0 (no timer) to 600.',
      );
    }

    List<Card>? deal;
    final dealText = body['deal'];
    if (dealText != null) {
      if (dealText is! String) {
        return const InvalidTableRequest('deal must be a string of cards.');
      }
      deal = [];
      for (final part in dealText.split(RegExp(r'\s+'))) {
        if (part.isEmpty) continue;
        final card = _codec.decodeCard(part);
        if (card == null) {
          return InvalidTableRequest('deal: "$part" is not a card.');
        }
        deal.add(card);
      }
    }

    final seatCount = body['seats'] ?? 4;
    if (seatCount != 4 && seatCount != 5) {
      return const InvalidTableRequest(
        'seats must be 4, or 5 when the dealer sits out.',
      );
    }
    seatCount as int;

    final countingAids = body['countingAids'] ?? true;
    if (countingAids is! bool) {
      return const InvalidTableRequest('countingAids must be true or false.');
    }

    final aiSeats = <int, AiKind>{};
    final aiJson = body['aiSeats'] ?? const <String, Object?>{};
    if (aiJson is! Map<String, Object?>) {
      return const InvalidTableRequest(
        'aiSeats must map seat numbers to AI kinds.',
      );
    }
    for (final MapEntry(:key, :value) in aiJson.entries) {
      final seat = int.tryParse(key);
      if (seat == null || seat < 0 || seat >= seatCount) {
        return InvalidTableRequest(
          'aiSeats: "$key" is not a seat (0-${seatCount - 1}).',
        );
      }
      final kind = AiKind.values.where((k) => k.name == value).firstOrNull;
      if (kind == null) {
        return InvalidTableRequest(
          'aiSeats: "$value" is not an AI '
          '(${AiKind.values.map((k) => k.name).join(', ')}).',
        );
      }
      aiSeats[seat] = kind;
    }

    return ValidTableRequest(
      CreateTableRequestDto(
        rounds: rounds,
        seed: seed as int?,
        deal: deal,
        aiSeats: aiSeats,
        gameEnd: gameEnd,
        allPass: allPass,
        isLeasterTricklessWinAllowed: tricklessWin,
        isRoundOfDoublesCutEnabled: cutDoubles,
        isTiedHandRoundOfDoubles: tiedHandDoubles,
        isPartnerOddsShown: partnerOdds,
        isLastTrickAutoPlayed: autoLastTrick,
        isAutoLayDown: autoLayDown,
        isObservingAllowed: allowObservers,
        isFaceUp: faceUp,
        turnSeconds: turnSeconds,
        seatCount: seatCount,
        isCountingAidAllowed: countingAids,
      ),
    );
  }
}
