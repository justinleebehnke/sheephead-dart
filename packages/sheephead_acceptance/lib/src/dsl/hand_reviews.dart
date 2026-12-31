import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import '../drivers/server_driver.dart';

/// Looking back through the finished hands of one server's tables.
class HandReviews {
  const HandReviews(this._driver);
  final ServerDriver _driver;

  /// The finished hand from deal [number] at table [code], as shown to the
  /// holder of [token]; null if the server refuses.
  Future<HandReviewDto?> at(String code, int number, String token) async {
    final response = await _driver.get(
      '/tables/$code/hands/$number/review?token=$token',
    );
    return response.status == 200
        ? const HandReviewCodec(ProtocolCodec()).decode(response.body)
        : null;
  }
}
