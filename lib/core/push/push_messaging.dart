import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// The parts of Firebase Cloud Messaging used by the app.
abstract class PushMessaging {
  /// Firebase messaging, or `null` where push is not set up (only Android is).
  static PushMessaging? createIfSupported() {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        Firebase.apps.isEmpty) {
      return null;
    }
    return _FirebasePushMessaging(FirebaseMessaging.instance);
  }

  Future<void> requestPermission();

  Future<String?> getToken();

  Future<void> deleteToken();

  Stream<String> get tokenRefreshes;

  /// Data of messages received while the app is in the foreground. Android
  /// does not display these.
  Stream<Map<String, dynamic>> get foregroundMessages;

  /// Data of notifications tapped while the app was in the background.
  Stream<Map<String, dynamic>> get openedMessages;

  /// Data of the notification that launched the app, if any.
  Future<Map<String, dynamic>?> initialMessage();
}

class _FirebasePushMessaging implements PushMessaging {
  _FirebasePushMessaging(this._messaging);

  final FirebaseMessaging _messaging;

  @override
  Future<void> requestPermission() => _messaging.requestPermission();

  @override
  Future<String?> getToken() => _messaging.getToken();

  @override
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<String> get tokenRefreshes => _messaging.onTokenRefresh;

  @override
  Stream<Map<String, dynamic>> get foregroundMessages =>
      FirebaseMessaging.onMessage.map((message) => message.data);

  @override
  Stream<Map<String, dynamic>> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp.map((message) => message.data);

  @override
  Future<Map<String, dynamic>?> initialMessage() async =>
      (await _messaging.getInitialMessage())?.data;
}
