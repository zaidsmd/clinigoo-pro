import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../app/config/api_constants.dart';

/// A single device position, reduced to what the server stores.
class ProLocationFix {
  const ProLocationFix({
    required this.latitude,
    required this.longitude,
    this.accuracy,
  });

  final double latitude;
  final double longitude;

  /// Horizontal accuracy in meters, when the platform reports one.
  final double? accuracy;
}

/// The parts of the geolocator plugin used by [ProLocationSync], so tests
/// can fake them without the real plugin.
abstract class ProLocationPlatform {
  Future<bool> isLocationServiceEnabled();

  Future<LocationPermission> checkPermission();

  Future<LocationPermission> requestPermission();

  Future<ProLocationFix> getCurrentPosition();

  Future<ProLocationFix?> getLastKnownPosition();
}

class GeolocatorProLocationPlatform implements ProLocationPlatform {
  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<ProLocationFix> getCurrentPosition() async {
    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    return _toFix(position);
  }

  @override
  Future<ProLocationFix?> getLastKnownPosition() async {
    final position = await Geolocator.getLastKnownPosition();
    return position == null ? null : _toFix(position);
  }

  ProLocationFix _toFix(Position position) => ProLocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
      );
}

/// Reports the signed-in professional's device location to the server when
/// the app opens (or resumes).
///
/// Location is optional and strictly best-effort: on web, when signed out,
/// when permission is refused, when GPS is off, or on any platform/network
/// error, the sync stops quietly. Failures are logged, never thrown, so the
/// UI is never blocked or disturbed. Positions are sent at most once per
/// [minInterval].
class ProLocationSync {
  ProLocationSync({
    required this.dio,
    required this.platform,
    required this.isAuthenticated,
    this.isWeb = kIsWeb,
    this.positionTimeout = const Duration(seconds: 10),
    this.minInterval = const Duration(minutes: 5),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Dio dio;
  final ProLocationPlatform platform;

  /// Whether a user is signed in (a stored access token is present).
  final Future<bool> Function() isAuthenticated;
  final bool isWeb;
  final Duration positionTimeout;
  final Duration minInterval;
  final DateTime Function() _clock;

  DateTime? _lastSentAt;
  bool _syncInFlight = false;

  /// Best-effort sync. Safe to call repeatedly and concurrently: overlapping
  /// calls are ignored and successful sends are throttled to [minInterval].
  Future<void> syncOnAppOpen() async {
    if (_syncInFlight || isWeb) return;

    final lastSentAt = _lastSentAt;
    if (lastSentAt != null && _clock().difference(lastSentAt) < minInterval) {
      return;
    }

    _syncInFlight = true;
    try {
      if (!await isAuthenticated()) return;
      if (!await platform.isLocationServiceEnabled()) return;

      var permission = await platform.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await platform.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }

      ProLocationFix? fix;
      try {
        fix = await platform.getCurrentPosition().timeout(positionTimeout);
      } on TimeoutException {
        fix = await platform.getLastKnownPosition();
      }
      if (fix == null) return;

      await dio.put<void>(
        ApiConstants.professionalLocation,
        data: {
          'latitude': fix.latitude,
          'longitude': fix.longitude,
          'accuracy': fix.accuracy,
        },
      );
      _lastSentAt = _clock();
    } catch (e) {
      debugPrint('[ProLocation] sync failed: $e');
    } finally {
      _syncInFlight = false;
    }
  }
}
