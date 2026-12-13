import 'dart:io';

import 'package:dio/dio.dart';

import '../../../app/config/api_constants.dart';
import '../../../core/api/api_client.dart';
import '../../../core/errors/app_exception.dart';
import '../domain/profile_update_result.dart';

/// Submits avatar/bio changes to `POST /api/professional/profile`.
///
/// A multipart POST is used (instead of PUT) because PHP does not parse
/// multipart bodies on PUT requests. The backend queues the changes for
/// admin approval when the professional is already validated.
class ProfessionalProfileRepository {
  ProfessionalProfileRepository({required ApiClient apiClient})
    : _dio = apiClient.dio;

  final Dio _dio;

  Future<ProfileUpdateResult> submitProfileChanges({
    String? bio,
    File? avatarFile,
  }) async {
    final formData = FormData();
    if (bio != null) {
      formData.fields.add(MapEntry('bio', bio));
    }
    if (avatarFile != null) {
      formData.files.add(
        MapEntry(
          'avatar',
          await MultipartFile.fromFile(
            avatarFile.path,
            filename: avatarFile.uri.pathSegments.last,
          ),
        ),
      );
    }

    try {
      final response = await _dio.post(
        ApiConstants.professionalProfile,
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return ProfileUpdateResult.fromJson(data);
      }
      return const ProfileUpdateResult(
        message: 'Profil mis à jour avec succès.',
        isPendingVerification: false,
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  AppException _handleDioError(DioException e) {
    final statusCode = e.response?.statusCode;
    final responseData = e.response?.data;

    if (statusCode == 422 && responseData is Map<String, dynamic>) {
      final message =
          responseData['message']?.toString() ??
          'Certaines informations sont invalides.';
      final errors = responseData['errors'] as Map<String, dynamic>?;
      if (errors != null && errors.isNotEmpty) {
        final firstErrorList = errors.values.first;
        if (firstErrorList is List && firstErrorList.isNotEmpty) {
          return ValidationException(
            firstErrorList.first.toString(),
            errors: errors,
          );
        }
      }
      return ValidationException(message, errors: errors);
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return const NetworkException();
    }

    return ServerException(
      responseData is Map
          ? responseData['message']?.toString() ??
                'Impossible d’envoyer vos modifications.'
          : 'Impossible d’envoyer vos modifications.',
    );
  }
}
