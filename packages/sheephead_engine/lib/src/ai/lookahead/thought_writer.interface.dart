import '../../player_id.dart';
import '../advice.dto.dart';
import 'thought_result.dto.dart';

abstract interface class IThoughtWriter {
  AdviceDto write(
    PlayerId player,
    ThoughtResultDto result, {
    required bool isHint,
  });
}
