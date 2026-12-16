import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/state/auth_providers.dart';
import '../data/pro_care_request_repository.dart';
import '../domain/pro_care_request.dart';

final proCareRequestRepositoryProvider =
    Provider<ProCareRequestRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ProCareRequestRepository(apiClient: apiClient);
});

final proDashboardProvider =
    FutureProvider.autoDispose<ProDashboardData>((ref) async {
  return ref.watch(proCareRequestRepositoryProvider).fetchDashboard();
});

typedef ProCareRequestsFilter = ({
  String scope,
  int? serviceId,
  String? date,
});

final proCareRequestsProvider = FutureProvider.autoDispose
    .family<ProCareRequestsPageData, ProCareRequestsFilter>((ref, filter) {
  return ref.watch(proCareRequestRepositoryProvider).fetchCareRequests(
        scope: filter.scope,
        serviceId: filter.serviceId,
        date: filter.date,
      );
});

final proCareRequestDetailProvider =
    FutureProvider.autoDispose.family<ProCareRequestDetailResult, int>((ref, id) {
  return ref.watch(proCareRequestRepositoryProvider).fetchDetail(id);
});
