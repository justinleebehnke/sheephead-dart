/// Plays one stand-alone hand dealt from a seed, with one watched seat and
/// the AI in every other.
abstract interface class IHandPlayer {
  /// The AI plays the watched seat too: its score there.
  int playAi(int seed, int seat);

  /// The strongest AI plays the watched seat: its score there.
  int playStrong(int seed, int seat);

  /// A novice (the AI with blunders) in the watched seat, the [run]-th of
  /// several: its score.
  int playNovice(int seed, int seat, int run);
}
