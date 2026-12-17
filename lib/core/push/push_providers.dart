import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/state/auth_providers.dart';
import 'push_messaging.dart';
import 'push_notification_client.dart';

final pushMessagingProvider = Provider<PushMessaging?>((ref) {
  return PushMessaging.createIfSupported();
});

final pushNotificationClientProvider = Provider<PushNotificationClient>((ref) {
  final client = PushNotificationClient(
    dio: ref.watch(apiClientProvider).dio,
    messaging: ref.watch(pushMessagingProvider),
  );
  ref.onDispose(client.dispose);
  return client;
});
