import 'dart:io';

import 'realtime_socket.dart';

class _IoRealtimeSocket implements RealtimeSocket {
  _IoRealtimeSocket(this._socket);

  final WebSocket _socket;

  @override
  Stream<dynamic> get stream => _socket;

  @override
  void send(String data) => _socket.add(data);

  @override
  Future<void> close() => _socket.close();
}

Future<RealtimeSocket> connectRealtimeSocket(
  Uri uri, {
  Map<String, dynamic>? headers,
}) async {
  final socket = await WebSocket.connect(
    uri.toString(),
    headers: headers,
  );
  socket.pingInterval = const Duration(seconds: 25);
  return _IoRealtimeSocket(socket);
}