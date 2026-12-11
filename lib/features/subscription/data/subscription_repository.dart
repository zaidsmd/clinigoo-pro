import 'package:dio/dio.dart';

import '../../../app/config/api_constants.dart';
import '../../../core/api/api_client.dart';
import '../../../core/errors/app_exception.dart';
import '../domain/subscription_plan.dart';

class SubscriptionRepository {
  SubscriptionRepository({required ApiClient apiClient})
      : _dio = apiClient.dio;

  final Dio _dio;

  Future<List<SubscriptionPlan>> fetchPlans({int? professionId}) async {
    try {
      final response = await _dio.get(
        ApiConstants.subscriptionPlans,
        queryParameters:
            professionId != null ? {'profession_id': professionId} : null,
      );
      final raw = response.data;
      final list = raw is List
          ? raw
          : (raw is Map<String, dynamic> && raw['data'] is List
              ? raw['data'] as List
              : const []);

      return list
          .whereType<Map<String, dynamic>>()
          .map(SubscriptionPlan.fromJson)
          .where((p) => p.isActive)
          .toList();
    } on DioException catch (e) {
      throw ServerException(
        e.response?.data is Map
            ? e.response?.data['message']?.toString() ??
                'Impossible de charger les plans d’abonnement.'
            : 'Impossible de charger les plans d’abonnement.',
      );
    }
  }

  Future<void> subscribe({
    required int planId,
    required String duration,
  }) async {
    try {
      await _dio.post(
        ApiConstants.professionalSubscribe,
        data: {
          'subscription_plan_id': planId,
          'duration': duration,
        },
      );
    } on DioException catch (e) {
      throw ServerException(
        e.response?.data is Map
            ? e.response?.data['message']?.toString() ??
                'Impossible d’activer cet abonnement.'
            : 'Impossible d’activer cet abonnement.',
      );
    }
  }
}
