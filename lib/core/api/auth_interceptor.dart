import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../app/config/api_constants.dart';
import '../../app/config/app_config.dart';
import '../auth/storage/token_storage.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor(
    this._tokenStorage, {
    this.onUnauthorized,
  });

  final TokenStorage _tokenStorage;
  final VoidCallback? onUnauthorized;

  Future<bool>? _meCheckFuture;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _tokenStorage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    options.headers['Accept'] = 'application/json';
    return handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401) {
      final path = err.requestOptions.path;

      // Ignore 401 on public auth endpoints (e.g. wrong login credentials).
      if (path.endsWith(ApiConstants.login) ||
          path.endsWith(ApiConstants.register)) {
        return handler.next(err);
      }

      if (path.endsWith(ApiConstants.me)) {
        await _expireSession();
        return handler.next(err);
      }

      final isSessionValid = await _verifySessionWithMe();
      if (!isSessionValid) {
        await _expireSession();
      }
    }

    return handler.next(err);
  }

  Future<bool> _verifySessionWithMe() {
    final existing = _meCheckFuture;
    if (existing != null) return existing;

    final future = _performMeCheck();
    _meCheckFuture = future;
    future.whenComplete(() {
      if (identical(_meCheckFuture, future)) {
        _meCheckFuture = null;
      }
    });
    return future;
  }

  Future<bool> _performMeCheck() async {
    final token = await _tokenStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      return false;
    }

    final checkDio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );

    try {
      await checkDio.get(ApiConstants.me);
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        return false;
      }
      return true;
    } catch (_) {
      return true;
    } finally {
      checkDio.close();
    }
  }

  Future<void> _expireSession() async {
    await _tokenStorage.clear();
    onUnauthorized?.call();
  }
}
