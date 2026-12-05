/// What an invite link shows before taking a seat.
class TableInviteDto {
  const TableInviteDto({
    required this.code,
    required this.host,
    required this.openSeats,
  });

  final String code;

  /// The first person seated, usually whoever opened the table; null if
  /// nobody has sat down yet.
  final String? host;

  final int openSeats;
}
