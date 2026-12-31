/// The server's answer to a sign-in link's code: [isReached] false if it
/// could not be asked; otherwise the [session] the code opened, or null if
/// the code is no good.
class OpenedSessionDto {
  const OpenedSessionDto({required this.isReached, this.session});
  final bool isReached;
  final String? session;
}
