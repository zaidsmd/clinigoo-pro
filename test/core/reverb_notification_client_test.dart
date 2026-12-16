import 'dart:async';
import 'dart:convert';

import 'package:clinigoo_pro/core/realtime/reverb_notification_client.dart';
import 'package:clinigoo_pro/core/realtime/reverb_socket.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSocket implements ReverbSocket {
  final _controller = StreamController<dynamic>();
  final sent = <Map<String, dynamic>>[];
  bool closed = false;

  void receive(String event, [Object? data]) =>
      _controller.add(jsonEncode({'event': event, 'data': jsonEncode(data)}));

  @override
  Stream<dynamic> get stream => _controller.stream;

  @override
  void send(String data) =>
      sent.add(jsonDecode(data) as Map<String, dynamic>);

  @override
  Future<void> close() async => closed = true;
}

void main() {
  late List<_FakeSocket> sockets;
  late int authFailures;
  late int subscribedCount;
  late List<Map<String, dynamic>> payloads;
  late ReverbNotificationClient client;

  setUp(() {
    sockets = [];
    authFailures = 0;
    subscribedCount = 0;
    payloads = [];

    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.contains('realtime/config')) {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  data: <String, dynamic>{
                    'enabled': true,
                    'key': 'key',
                    'host': 'ws.test',
                    'port': 443,
                    'scheme': 'https',
                    'auth_endpoint': '/api/broadcasting/auth',
                  },
                ),
              );
            }
            if (authFailures > 0) {
              authFailures--;
              return handler.reject(DioException(requestOptions: options));
            }
            handler.resolve(
              Response(
                requestOptions: options,
                data: <String, dynamic>{'auth': 'key:signature'},
              ),
            );
          },
        ),
      );

    client = ReverbNotificationClient(
      dio: dio,
      userId: 7,
      onNotificationPayload: payloads.add,
      onSubscribed: () => subscribedCount++,
      connectSocket: (_) async {
        final socket = _FakeSocket();
        sockets.add(socket);
        return socket;
      },
      subscribeTimeout: const Duration(milliseconds: 80),
      retryDelays: const [Duration(milliseconds: 5)],
    );
  });

  tearDown(() => client.dispose());

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  void establish(_FakeSocket socket) => socket.receive(
        'pusher:connection_established',
        {'socket_id': '1.1', 'activity_timeout': 30},
      );

  test('retries when channel authorization fails', () async {
    authFailures = 1;
    await client.start();
    establish(sockets.single);
    await settle();

    expect(sockets, hasLength(2));
    expect(sockets.first.closed, isTrue);

    establish(sockets.last);
    await settle();
    expect(sockets.last.sent.single['event'], 'pusher:subscribe');
  });

  test('reconnects when the server never confirms the subscription', () async {
    await client.start();
    establish(sockets.single);
    await Future<void>.delayed(const Duration(milliseconds: 110));

    expect(sockets.length, greaterThan(1));
    expect(subscribedCount, 0);
  });

  test('reports every confirmed subscription so missed data is refetched',
      () async {
    await client.start();
    establish(sockets.single);
    sockets.single.receive('pusher_internal:subscription_succeeded', {});
    await settle();
    expect(subscribedCount, 1);

    await client.reconnectNow();
    expect(sockets.first.closed, isTrue);
    sockets.last.receive('pusher_internal:subscription_succeeded', {});
    await settle();
    expect(subscribedCount, 2);
  });

  test('delivers notifications and stops after dispose', () async {
    await client.start();
    sockets.single.receive('notification.created', {'id': 1});
    await settle();
    expect(payloads, [
      {'id': 1},
    ]);

    client.dispose();
    await settle();
    expect(sockets, hasLength(1));
    expect(sockets.single.closed, isTrue);
  });
}
