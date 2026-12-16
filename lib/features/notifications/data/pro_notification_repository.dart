import 'package:dio/dio.dart';

import '../../../app/config/api_constants.dart';
import '../../../core/api/api_client.dart';
import '../../../core/errors/app_exception.dart';
import '../domain/pro_notification.dart';

class ProNotificationRepository {
  ProNotificationRepository({required ApiClient apiClient})
      : _dio = apiClient.dio;

  final Dio _dio;

  Future<ProNotificationsData> fetchNotifications() async {
    try {
      final response = await _dio.get(ApiConstants.notifications);
      final map = response.data as Map<String, dynamic>;
      final items = (map['items'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ProNotification.fromJson)
          .toList();
      final unreadCount =
          int.tryParse(map['unread_count']?.toString() ?? '') ??
              items.where((n) => !n.read).length;

      return ProNotificationsData(items: items, unreadCount: unreadCount);
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible de charger vos notifications.');
    }
  }

  Future<void> markRead(int id) async {
    try {
      await _dio.patch('${ApiConstants.notifications}/$id');
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible de marquer la notification comme lue.');
    }
  }

  Future<void> markAllRead() async {
    try {
      await _dio.patch(ApiConstants.notifications);
    } on DioException catch (e) {
      throw _mapError(e, 'Impossible de marquer les notifications comme lues.');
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
