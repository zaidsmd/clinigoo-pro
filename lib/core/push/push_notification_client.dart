import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../app/config/api_constants.dart';
import 'push_messaging.dart';

/// Links this device to the signed-in user so the server can reach it while
/// the app is closed. Does nothing when [messaging] is `null`.
///
/// Push is optional: failures are logged, never thrown.
class PushNotificationClient {
  PushNotificationClient({
    required this.dio,
    required this.messaging,
    this.unregisterTimeout = const Duration(seconds: 3),
  });

  final Dio dio;
  final PushMessaging? messaging;
  final Duration unregisterTimeout;

  final _subscriptions = <StreamSubscription<dynamic>>[];

  /// Firebase calls run one at a time, so a sign-in right after a sign-out
  /// cannot register a token that is being deleted.
  Future<void> _queue = Future.value();

  /// Language of the signed-in user, or `null` when signed out.
  String? _languageCode;

  /// Last `token:language` pair accepted by the server.
  String? _registered;
  String? _token;
  bool _permissionRequested = false;

  /// Starts reporting tapped notifications, including the one that launched
  /// the app, and messages received in the foreground.
  void listen({
    required void Function(Map<String, dynamic> data) onOpened,
    required VoidCallback onForegroundMessage,
  }) {
    final messaging = this.messaging;
    if (messaging == null) return;

    _subscriptions.addAll([
      messaging.openedMessages.listen(onOpened),
      messaging.foregroundMessages.listen((_) => onForegroundMessage()),
      messaging.tokenRefreshes.listen((_) {
        final languageCode = _languageCode;
        if (languageCode != null) register(languageCode);
      }),
    ]);
    _enqueue('initial message', () async {
      final data = await messaging.initialMessage();
      if (data != null) onOpened(data);
    });
  }

  /// Registers the device for the signed-in user. Safe to call repeatedly: the
  /// server is only contacted when something changed or the last call failed.
  Future<void> register(String languageCode) {
    final messaging = this.messaging;
    if (messaging == null) return Future.value();
    _languageCode = languageCode;

    return _enqueue('registration', () async {
      if (_languageCode != languageCode) return;
      final token = await messaging.getToken();
      if (token == null || _languageCode != languageCode) return;
      _token = token;

      final registration = '$token:$languageCode';
      if (_registered != registration) {
        await dio.post<void>(
          ApiConstants.deviceTokens,
          data: {'token': token, 'locale': languageCode},
        );
        // Signed out meanwhile: the next user must register again.
        if (_languageCode != null) _registered = registration;
      }

      if (!_permissionRequested) {
        _permissionRequested = true;
        // Not awaited: the system dialog stays open until the user answers.
        unawaited(
          messaging.requestPermission().catchError((Object e) {
            debugPrint('[Push] permission request failed: $e');
          }),
        );
      }
    });
  }

  /// Tells the server to stop reaching this device. Call it before signing
  /// out, while the session is still valid.
  Future<void> unregister() async {
    final token = _token;
    if (messaging == null || token == null) return;
    _languageCode = null;
    _registered = null;
    try {
      await dio
          .delete<void>(ApiConstants.deviceTokens, data: {'token': token})
          .timeout(unregisterTimeout);
    } catch (e) {
      debugPrint('[Push] unregistration failed: $e');
    }
  }

  /// Invalidates the device token once signed out, whether the user asked for
  /// it or the session expired.
  Future<void> forget() {
    final messaging = this.messaging;
    if (messaging == null) return Future.value();
    _languageCode = null;
    _registered = null;
    _token = null;

    return _enqueue('token deletion', messaging.deleteToken);
  }

  Future<void> _enqueue(String label, Future<void> Function() action) {
    return _queue = _queue.then((_) async {
      try {
        await action();
      } catch (e) {
        debugPrint('[Push] $label failed: $e');
      }
    });
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }
}
