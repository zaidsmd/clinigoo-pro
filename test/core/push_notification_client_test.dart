import 'dart:async';

import 'package:clinigoo_pro/core/push/push_messaging.dart';
import 'package:clinigoo_pro/core/push/push_notification_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMessaging implements PushMessaging {
  final refreshes = StreamController<String>.broadcast();
  final calls = <String>[];
  String token = 'token-1';
  Map<String, dynamic>? launchData;

  @override
  Future<void> requestPermission() async => calls.add('permission');

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> deleteToken() async {
    calls.add('delete');
    token = 'token-2';
  }

  @override
  Stream<String> get tokenRefreshes => refreshes.stream;

  @override
  Stream<Map<String, dynamic>> get foregroundMessages => const Stream.empty();

  @override
  Stream<Map<String, dynamic>> get openedMessages => const Stream.empty();

  @override
  Future<Map<String, dynamic>?> initialMessage() async => launchData;
}

void main() {
  late _FakeMessaging messaging;
  late List<String> requests;
  late bool serverDown;
  late PushNotificationClient client;

  setUp(() {
    messaging = _FakeMessaging();
    requests = [];
    serverDown = false;
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final data = options.data as Map;
            requests.add(
              [options.method, data['token'], ?data['locale']].join(' '),
            );
            if (serverDown) {
              return handler.reject(DioException(requestOptions: options));
            }
            handler.resolve(Response(requestOptions: options));
          },
        ),
      );
    client = PushNotificationClient(dio: dio, messaging: messaging);
  });

  tearDown(() => client.dispose());

  test('registers once and again when the language changes', () async {
    await client.register('fr');
    await client.register('fr');
    await client.register('ar');

    expect(requests, ['POST token-1 fr', 'POST token-1 ar']);
    expect(messaging.calls, ['permission']);
  });

  test('retries a registration the server did not receive', () async {
    serverDown = true;
    await client.register('fr');
    serverDown = false;
    await client.register('fr');

    expect(requests, ['POST token-1 fr', 'POST token-1 fr']);
  });

  test('registers the new token when Firebase replaces it', () async {
    client.listen(onOpened: (_) {}, onForegroundMessage: () {});
    await client.register('fr');
    messaging
      ..token = 'token-9'
      ..refreshes.add('token-9');
    await pumpEventQueue();

    expect(requests, ['POST token-1 fr', 'POST token-9 fr']);
  });

  test('signing out releases the device before the next user', () async {
    await client.register('fr');
    await client.unregister();
    unawaited(client.forget());
    await client.register('fr');

    expect(requests, [
      'POST token-1 fr',
      'DELETE token-1',
      'POST token-2 fr',
    ]);
    expect(messaging.calls, ['permission', 'delete']);
  });

  test('a token refreshed while signed out is not registered', () async {
    client.listen(onOpened: (_) {}, onForegroundMessage: () {});
    await client.register('fr');
    await client.forget();
    messaging.refreshes.add('token-2');
    await pumpEventQueue();

    expect(requests, ['POST token-1 fr']);
  });

  test('reports the notification that launched the app', () async {
    messaging.launchData = {'type': 'message'};
    final opened = <Map<String, dynamic>>[];
    client.listen(onOpened: opened.add, onForegroundMessage: () {});
    await pumpEventQueue();

    expect(opened, [
      {'type': 'message'},
    ]);
  });

  test('does nothing when push is not supported', () async {
    final unsupported = PushNotificationClient(dio: Dio(), messaging: null)
      ..listen(onOpened: (_) {}, onForegroundMessage: () {});

    await unsupported.register('fr');
    await unsupported.unregister();
    await unsupported.forget();
  });
}
