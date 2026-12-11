import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/state/auth_controller.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../data/subscription_repository.dart';
import '../domain/subscription_plan.dart';

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return SubscriptionRepository(apiClient: apiClient);
});

final subscriptionPlansProvider =
    FutureProvider.autoDispose<List<SubscriptionPlan>>((ref) async {
  final repo = ref.watch(subscriptionRepositoryProvider);
  final authState = ref.watch(authControllerProvider);
  final professionId =
      authState is Authenticated ? authState.user.professionId : null;
  return repo.fetchPlans(professionId: professionId);
});
