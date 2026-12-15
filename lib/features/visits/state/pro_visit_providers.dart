import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/state/auth_providers.dart';
import '../data/pro_visit_repository.dart';
import '../domain/pro_visit.dart';

final proVisitRepositoryProvider = Provider<ProVisitRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ProVisitRepository(apiClient: apiClient);
});

final proVisitsProvider = FutureProvider.autoDispose
    .family<ProVisitsPageData, String?>((ref, status) {
  return ref.watch(proVisitRepositoryProvider).fetchVisits(status: status);
});

final proVisitDetailProvider =
    FutureProvider.autoDispose.family<ProVisit, int>((ref, visitId) {
  return ref.watch(proVisitRepositoryProvider).fetchVisitDetail(visitId);
});
