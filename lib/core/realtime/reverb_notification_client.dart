import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../app/config/api_constants.dart';
import 'reverb_socket.dart';

/// Lightweight Pusher/Laravel Reverb WebSocket client for private user notifications.
///
/// A connection only counts as healthy once the server confirms the channel
/// subscription. Anything short of that is closed and retried with backoff.
class ReverbNotificationClient {
  ReverbNotificationClient({
    required this.dio,
    required this.userId,
    required this.onNotificationPayload,
    this.onSubscribed,
    this.connectSocket = connectReverbSocket,
    this.subscribeTimeout = const Duration(seconds: 20),
    this.retryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 8),
      Duration(seconds: 15),
      Duration(seconds: 30),
    ],
  });

  final Dio dio;
  final int userId;
  final void Function(Map<String, dynamic> payload) onNotificationPayload;

  /// Called every time the private channel becomes live. Events sent while
  /// disconnected are not replayed, so callers should refetch their data here.
  final VoidCallback? onSubscribed;

  final Future<ReverbSocket> Function(Uri uri) connectSocket;
  final Duration subscribeTimeout;
  final List<Duration> retryDelays;

  ReverbSocket? _socket;
  StreamSubscription<dynamic>? _sub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  Timer? _subscribeTimer;
  bool _disposed = false;
  bool _awaitingPong = false;
  int _retryAttempt = 0;

  /// Identifies the current connection so late async results of an older one
  /// are ignored.
  int _generation = 0;

  String get _channelName => 'private-users.$userId';

  Future<void> start() async {
    if (_disposed || kIsWeb) return;
    await _connect();
  }

  /// Drops the current connection and connects again right away, e.g. when the
  /// app returns to the foreground and the socket may be silently dead.
  Future<void> reconnectNow() async {
    if (_disposed || kIsWeb) return;
    _retryAttempt = 0;
    await _connect();
  }

  bool _isCurrent(int generation) => !_disposed && generation == _generation;

  Future<void> _connect() async {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _cleanupSocket();
    final generation = ++_generation;

    try {
      final res = await dio.get<dynamic>(ApiConstants.realtimeConfig);
      if (!_isCurrent(generation)) return;
      final config = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : null;
      if (config == null) {
        _scheduleReconnect(generation);
        return;
      }
      // Disabled on the server: checked again by the next [reconnectNow].
      if (config['enabled'] != true) return;

      final key = config['key']?.toString() ?? '';
      final host = config['host']?.toString() ?? '';
      final port = int.tryParse(config['port']?.toString() ?? '') ?? 8080;
      final scheme = (config['scheme']?.toString() ?? 'http').toLowerCase();
      final authEndpoint =
          config['auth_endpoint']?.toString() ?? ApiConstants.broadcastingAuth;

      if (key.isEmpty || host.isEmpty) return;

      final wsScheme = scheme == 'https' ? 'wss' : 'ws';
      final isDefaultPort =
          (wsScheme == 'wss' && port == 443) || (wsScheme == 'ws' && port == 80);

      final uri = Uri(
        scheme: wsScheme,
        host: host,
        port: isDefaultPort ? null : port,
        path: '/app/$key',
        queryParameters: const {
          'protocol': '7',
          'client': 'clinigoo-flutter',
          'version': '1.0',
          'flash': 'false',
        },
      );

      final socket = await connectSocket(uri);
      if (!_isCurrent(generation)) {
        await socket.close();
        return;
      }

      _socket = socket;
      _subscribeTimer = Timer(
        subscribeTimeout,
        () => _scheduleReconnect(generation),
      );
      _sub = socket.stream.listen(
        (raw) => _handleMessage(raw, authEndpoint, generation),
        onError: (_) => _scheduleReconnect(generation),
        onDone: () => _scheduleReconnect(generation),
        cancelOnError: true,
      );
    } catch (e) {
      debugPrint('[Reverb] connection failed: $e');
      _scheduleReconnect(generation);
    }
  }

  Future<void> _handleMessage(
    dynamic raw,
    String authEndpoint,
    int generation,
  ) async {
    if (!_isCurrent(generation) || raw is! String) return;
    _awaitingPong = false;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final rawData = decoded['data'];

      switch (decoded['event']?.toString() ?? '') {
        case 'pusher:connection_established':
          final data = _decodeDataMap(rawData);
          final socketId = data?['socket_id']?.toString();
          final timeoutSec =
              int.tryParse(data?['activity_timeout']?.toString() ?? '') ?? 30;
          _startPing(Duration(seconds: timeoutSec.clamp(15, 60)), generation);
          if (socketId != null && socketId.isNotEmpty) {
            await _subscribePrivate(socketId, authEndpoint, generation);
          }
        case 'pusher_internal:subscription_succeeded':
          _subscribeTimer?.cancel();
          _subscribeTimer = null;
          _retryAttempt = 0;
          onSubscribed?.call();
        case 'pusher:error' ||
              'pusher:subscription_error' ||
              'pusher_internal:subscription_error':
          debugPrint('[Reverb] server error: $rawData');
          _scheduleReconnect(generation);
        case 'pusher:ping':
          _socket?.send(jsonEncode({'event': 'pusher:pong', 'data': {}}));
        case 'notification.created' || '.notification.created':
          final payload = _decodeDataMap(rawData);
          if (payload != null) onNotificationPayload(payload);
      }
    } catch (e) {
      debugPrint('[Reverb] message ignored: $e');
    }
  }

  Future<void> _subscribePrivate(
    String socketId,
    String authEndpoint,
    int generation,
  ) async {
    try {
      final res = await dio.post<dynamic>(
        authEndpoint,
        data: {
          'socket_id': socketId,
          'channel_name': _channelName,
        },
      );
      if (!_isCurrent(generation)) return;
      final auth = res.data is Map ? res.data['auth']?.toString() : null;
      if (auth == null || auth.isEmpty) {
        _scheduleReconnect(generation);
        return;
      }
      _socket?.send(
        jsonEncode({
          'event': 'pusher:subscribe',
          'data': {
            'channel': _channelName,
            'auth': auth,
          },
        }),
      );
    } catch (e) {
      debugPrint('[Reverb] channel authorization failed: $e');
      _scheduleReconnect(generation);
    }
  }

  Map<String, dynamic>? _decodeDataMap(dynamic rawData) {
    final value =
        rawData is String && rawData.isNotEmpty ? jsonDecode(rawData) : rawData;
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    return null;
  }

  void _startPing(Duration interval, int generation) {
    _pingTimer?.cancel();
    _awaitingPong = false;
    _pingTimer = Timer.periodic(interval, (_) {
      // Nothing received since the previous ping: the connection is dead.
      if (_awaitingPong) {
        _scheduleReconnect(generation);
        return;
      }
      _awaitingPong = true;
      _socket?.send(jsonEncode({'event': 'pusher:ping', 'data': {}}));
    });
  }

  void _scheduleReconnect(int generation) {
    if (!_isCurrent(generation)) return;
    _generation++;
    _cleanupSocket();
    _reconnectTimer?.cancel();
    final delay = retryDelays[_retryAttempt.clamp(0, retryDelays.length - 1)];
    _retryAttempt++;
    _reconnectTimer = Timer(delay, _connect);
  }

  void _cleanupSocket() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _subscribeTimer?.cancel();
    _subscribeTimer = null;
    _awaitingPong = false;
    _sub?.cancel();
    _sub = null;
    _socket?.close();
    _socket = null;
  }

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _cleanupSocket();
  }
}
