import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/state/auth_providers.dart';
import '../data/professional_profile_repository.dart';

final professionalProfileRepositoryProvider =
    Provider<ProfessionalProfileRepository>((ref) {
      final apiClient = ref.watch(apiClientProvider);
      return ProfessionalProfileRepository(apiClient: apiClient);
    });
