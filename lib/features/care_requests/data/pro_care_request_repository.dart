import 'package:dio/dio.dart';

import '../../../app/config/api_constants.dart';
import '../../../core/api/api_client.dart';
import '../../../core/errors/app_exception.dart';
import '../domain/pro_care_request.dart';

sealed class ProCareRequestDetailResult {
  const ProCareRequestDetailResult();
}

class ProCareRequestAvailable extends ProCareRequestDetailResult {
  const ProCareRequestAvailable(this.request);
  final ProCareRequest request;
}

class ProCareRequestUnavailable extends ProCareRequestDetailResult {
  const ProCareRequestUnavailable({
    required this.message,
    this.isCancelled = false,
  });

  final String message;
  final bool isCancelled;
}

class ProCareRequestRepository {
  ProCareRequestRepository({required ApiClient apiClient})
      : _dio = apiClient.dio;

  final Dio _dio;

  Future<ProDashboardData> fetchDashboard() async {
    try {
      final response = await _dio.get(ApiConstants.professionalDashboard);
      return ProDashboardData.fromJson(
        response.data as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible de charger le tableau de bord.');
    }
  }

  Future<ProCareRequestsPageData> fetchCareRequests({
    String scope = 'available',
    int? serviceId,
    String? date,
  }) async {
    try {
      final query = <String, dynamic>{'scope': scope};
      if (serviceId != null) query['service_id'] = serviceId;
      if (date != null && date.isNotEmpty) query['date'] = date;

      final response = await _dio.get(
        ApiConstants.professionalCareRequests,
        queryParameters: query,
      );
      final map = response.data as Map<String, dynamic>;
      final items = (map['data'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ProCareRequest.fromJson)
          .toList();
      final services = (map['services'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ProServiceFilterItem.fromJson)
          .toList();

      return ProCareRequestsPageData(items: items, services: services);
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible de charger les demandes de soins.');
    }
  }

  Future<ProCareRequestDetailResult> fetchDetail(int id) async {
    try {
      final response = await _dio.get(
        '${ApiConstants.professionalCareRequests}/$id',
      );
      return ProCareRequestAvailable(
        ProCareRequest.fromJson(response.data as Map<String, dynamic>),
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      if (statusCode == 410 || statusCode == 403 || statusCode == 404) {
        final data = e.response?.data;
        final map = data is Map<String, dynamic> ? data : null;
        final code = map?['code']?.toString();
        final isCancelled =
            statusCode == 410 || code == 'CARE_REQUEST_CANCELLED';
        final msg = map?['message']?.toString();
        return ProCareRequestUnavailable(
          message: (msg != null && msg.isNotEmpty)
              ? msg
              : (isCancelled
                    ? 'Cette demande a été annulée par le patient et n’est plus disponible.'
                    : 'Cette demande n’est plus disponible.'),
          isCancelled: isCancelled,
        );
      }
      throw _mapError(e, 'Impossible de charger les détails de cette demande.');
    }
  }

  Future<ProCareRequest> acceptCareRequest(int id) async {
    try {
      final response = await _dio.post(
        '${ApiConstants.professionalCareRequests}/$id/accept',
      );
      final map = response.data as Map<String, dynamic>;
      return ProCareRequest.fromJson(
        map['care_request'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible d’accepter cette demande.');
    }
  }

  Future<ProCareRequest> makeOffer({
    required int careRequestId,
    required double proposedPrice,
    String? proposedDate,
    String? proposedTime,
    String? message,
  }) async {
    try {
      final response = await _dio.post(
        '${ApiConstants.professionalCareRequests}/$careRequestId/offers',
        data: {
          'proposed_price': proposedPrice,
          if (proposedDate != null && proposedDate.isNotEmpty)
            'proposed_date': proposedDate,
          if (proposedTime != null && proposedTime.isNotEmpty)
            'proposed_time': proposedTime,
          if (message != null && message.trim().isNotEmpty)
            'message': message.trim(),
        },
      );
      final map = response.data as Map<String, dynamic>;
      return ProCareRequest.fromJson(
        map['care_request'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible d’envoyer votre offre.');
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
