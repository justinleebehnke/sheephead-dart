/// One live connection to a seat: messages in, messages out.
abstract interface class IGameSocket {
  /// Ends when the connection drops.
  Stream<Object?> get messages;
  void send(String message);
}

abstract interface class ISocketConnector {
  /// Connects to the same seat again. Throws when the server can't be
  /// reached or refuses.
  Future<IGameSocket> connect();
}
