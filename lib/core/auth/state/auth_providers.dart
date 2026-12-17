import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/api_client.dart';
import '../../push/push_providers.dart';
import '../repositories/api_auth_repository.dart';
import '../repositories/auth_repository.dart';
import '../storage/token_storage.dart';
import 'auth_controller.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage();
});

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  return ApiClient(
    tokenStorage,
    onUnauthorized: () {
      Future.microtask(() {
        ref.read(authControllerProvider.notifier).forceUnauthenticated();
      });
    },
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);
  return ApiAuthRepository(
    apiClient: apiClient,
    tokenStorage: tokenStorage,
  );
});

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return AuthController(
    repository,
    beforeLogout: () => ref.read(pushNotificationClientProvider).unregister(),
  );
});
