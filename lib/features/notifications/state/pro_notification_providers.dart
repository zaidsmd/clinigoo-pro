import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/state/auth_providers.dart';
import '../data/pro_notification_repository.dart';
import '../domain/pro_notification.dart';

final proNotificationRepositoryProvider =
    Provider<ProNotificationRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ProNotificationRepository(apiClient: apiClient);
});

final proNotificationsProvider =
    FutureProvider.autoDispose<ProNotificationsData>((ref) {
  return ref.watch(proNotificationRepositoryProvider).fetchNotifications();
});

/// Incremented when Reverb delivers a message/visit update for a specific visit
/// so an open [VisitChatScreen] refreshes instantaneously.
final proVisitChatRefreshSignalProvider =
    StateProvider.family<int, int>((ref, visitId) => 0);
