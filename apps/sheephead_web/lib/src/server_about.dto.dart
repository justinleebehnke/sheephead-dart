/// What the server says about itself at `GET /about`.
class ServerAboutDto {
  const ServerAboutDto({required this.version, required this.build});
  final String version;
  final String build;
}
