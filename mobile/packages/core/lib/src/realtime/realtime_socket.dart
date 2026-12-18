import 'realtime_socket_stub.dart'
    if (dart.library.io) 'realtime_socket_io.dart' as impl;

abstract interface class RealtimeSocket {
  Stream<dynamic> get stream;
  void send(String data);
  Future<void> close();
}

Future<RealtimeSocket> openRealtimeSocket(
  Uri uri, {
  Map<String, dynamic>? headers,
}) {
  return impl.connectRealtimeSocket(uri, headers: headers);
}