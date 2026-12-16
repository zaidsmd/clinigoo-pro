import 'dart:io';

import 'reverb_socket.dart';

class _IoReverbSocket implements ReverbSocket {
  _IoReverbSocket(this._ws);

  final WebSocket _ws;

  @override
  Stream<dynamic> get stream => _ws;

  @override
  void send(String data) {
    if (_ws.readyState == WebSocket.open) {
      _ws.add(data);
    }
  }

  @override
  Future<void> close() async {
    try {
      await _ws.close();
    } catch (_) {}
  }
}

Future<ReverbSocket> connect(Uri uri) async {
  final ws = await WebSocket.connect(uri.toString()).timeout(
    const Duration(seconds: 12),
  );
  return _IoReverbSocket(ws);
}
