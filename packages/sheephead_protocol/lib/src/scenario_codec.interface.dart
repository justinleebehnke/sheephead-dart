import 'scenario.dto.dart';

/// Reads and writes a scenario file. Decoding returns null for input that
/// is not one.
abstract interface class IScenarioCodec {
  Map<String, Object?> encodeFile(ScenarioFileDto file);
  ScenarioFileDto? decodeFile(Object? json);
}
