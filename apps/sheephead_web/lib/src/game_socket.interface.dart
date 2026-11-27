abstract interface class IGameSocket {
  /// Ends when the connection drops.
  Stream<Object?> get messages;
  void send(String message);
  void close();
}

abstract interface class ISocketConnector {
  /// Connects to the seat again. Throws when that fails.
  Future<IGameSocket> connect();
}
