import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/state/auth_providers.dart';
import 'pro_location_sync.dart';

final proLocationPlatformProvider = Provider<ProLocationPlatform>((ref) {
  return GeolocatorProLocationPlatform();
});

final proLocationSyncProvider = Provider<ProLocationSync>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  return ProLocationSync(
    dio: ref.watch(apiClientProvider).dio,
    platform: ref.watch(proLocationPlatformProvider),
    isAuthenticated: () async {
      final token = await tokenStorage.getAccessToken();
      return token != null && token.isNotEmpty;
    },
  );
});
