import 'reverb_socket_stub.dart'
    if (dart.library.io) 'reverb_socket_io.dart' as impl;

abstract class ReverbSocket {
  Stream<dynamic> get stream;
  void send(String data);
  Future<void> close();
}

Future<ReverbSocket> connectReverbSocket(Uri uri) => impl.connect(uri);
