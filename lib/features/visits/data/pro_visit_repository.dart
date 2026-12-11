import 'package:dio/dio.dart';

import '../../../app/config/api_constants.dart';
import '../../../core/api/api_client.dart';
import '../../../core/errors/app_exception.dart';
import '../domain/pro_visit.dart';

class ProVisitRepository {
  ProVisitRepository({required ApiClient apiClient}) : _dio = apiClient.dio;

  final Dio _dio;

  Future<ProVisitsPageData> fetchVisits({String? status}) async {
    try {
      final query = <String, dynamic>{};
      if (status != null && status.isNotEmpty) {
        query['status'] = status;
      }

      final response = await _dio.get(
        ApiConstants.professionalVisits,
        queryParameters: query.isEmpty ? null : query,
      );
      final map = response.data as Map<String, dynamic>;
      final items = (map['data'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ProVisit.fromJson)
          .toList();

      final rawCounts = map['counts'] as Map<String, dynamic>? ?? const {};
      final counts = <String, int>{
        for (final entry in rawCounts.entries)
          entry.key: int.tryParse(entry.value?.toString() ?? '0') ?? 0,
      };

      return ProVisitsPageData(items: items, counts: counts);
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible de charger vos visites.');
    }
  }

  Future<ProVisit> updateVisitStatus(int visitId, String status) async {
    try {
      final response = await _dio.put(
        '${ApiConstants.professionalVisits}/$visitId/status',
        data: {'status': status},
      );
      final map = response.data as Map<String, dynamic>;
      return ProVisit.fromJson(map['visit'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible de mettre à jour le statut de la visite.');
    }
  }

  AppException _mapError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map<String, dynamic>) {
      final msg = data['message']?.toString();
      if (msg != null && msg.isNotEmpty) {
        return ServerException(msg);
      }
    }
    return ServerException(fallback);
  }
}
