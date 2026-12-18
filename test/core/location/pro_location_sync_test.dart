import 'dart:async';

import 'package:clinigoo_pro/app/config/api_constants.dart';
import 'package:clinigoo_pro/core/location/pro_location_sync.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

class _FakeLocationPlatform implements ProLocationPlatform {
  bool serviceEnabled = true;
  bool authenticated = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission? requestResult;
  Object? positionError;
  ProLocationFix fix = const ProLocationFix(
    latitude: 33.5731108,
    longitude: -7.5898435,
    accuracy: 12.5,
  );
  ProLocationFix? lastKnownFix;
  int requestPermissionCalls = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requestPermissionCalls++;
    return requestResult ?? permission;
  }

  @override
  Future<ProLocationFix> getCurrentPosition() async {
    final error = positionError;
    if (error != null) throw error;
    return fix;
  }

  @override
  Future<ProLocationFix?> getLastKnownPosition() async => lastKnownFix;
}

void main() {
  late _FakeLocationPlatform platform;
  late List<RequestOptions> requests;
  late bool serverDown;
  late ProLocationSync sync;

  setUp(() {
    platform = _FakeLocationPlatform();
    requests = [];
    serverDown = false;
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            if (serverDown) {
              return handler.reject(DioException(requestOptions: options));
            }
            handler.resolve(
              Response(requestOptions: options, statusCode: 200),
            );
          },
        ),
      );
    sync = ProLocationSync(
      dio: dio,
      platform: platform,
      isAuthenticated: () async => platform.authenticated,
    );
  });

  test('sends one PUT with the current position when permission is granted',
      () async {
    await sync.syncOnAppOpen();

    expect(requests, hasLength(1));
    expect(requests.single.method, 'PUT');
    expect(requests.single.path, ApiConstants.professionalLocation);
    expect(requests.single.data, {
      'latitude': 33.5731108,
      'longitude': -7.5898435,
      'accuracy': 12.5,
    });
  });

  test('requests permission once when denied, then sends when granted',
      () async {
    platform.permission = LocationPermission.denied;
    platform.requestResult = LocationPermission.whileInUse;

    await sync.syncOnAppOpen();

    expect(platform.requestPermissionCalls, 1);
    expect(requests, hasLength(1));
  });

  test('does nothing when permission stays denied', () async {
    platform.permission = LocationPermission.denied;
    platform.requestResult = LocationPermission.denied;

    await expectLater(sync.syncOnAppOpen(), completes);
    expect(requests, isEmpty);
  });

  test('does nothing when permission is deniedForever', () async {
    platform.permission = LocationPermission.deniedForever;

    await expectLater(sync.syncOnAppOpen(), completes);
    expect(platform.requestPermissionCalls, 0);
    expect(requests, isEmpty);
  });

  test('does not throw when reading the position fails', () async {
    platform.positionError = StateError('position unavailable');

    await expectLater(sync.syncOnAppOpen(), completes);
    expect(requests, isEmpty);
  });

  test('falls back to the last known position on timeout', () async {
    platform.positionError = TimeoutException('timed out');
    platform.lastKnownFix = const ProLocationFix(
      latitude: 33.0,
      longitude: -7.5,
      accuracy: 40,
    );

    await sync.syncOnAppOpen();

    expect(requests, hasLength(1));
    expect(requests.single.data, {
      'latitude': 33.0,
      'longitude': -7.5,
      'accuracy': 40.0,
    });
  });

  test('does not throw when the network fails', () async {
    serverDown = true;

    await expectLater(sync.syncOnAppOpen(), completes);
    expect(requests, hasLength(1));
  });

  test('does not send a second request within five minutes', () async {
    await sync.syncOnAppOpen();
    await sync.syncOnAppOpen();

    expect(requests, hasLength(1));
  });

  test('does nothing when no user is authenticated', () async {
    platform.authenticated = false;

    await expectLater(sync.syncOnAppOpen(), completes);
    expect(requests, isEmpty);
  });

  test('does nothing when location services are disabled', () async {
    platform.serviceEnabled = false;

    await expectLater(sync.syncOnAppOpen(), completes);
    expect(requests, isEmpty);
  });
}
