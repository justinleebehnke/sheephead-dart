/// The server's answer about a session: [isReached] false if it could not
/// be asked; otherwise [email] is whose session it is, or null for none,
/// and [name] the name they chose, or null if none yet.
class WhoAmIDto {
  const WhoAmIDto({required this.isReached, this.email, this.name});
  final bool isReached;
  final String? email;
  final String? name;
}
