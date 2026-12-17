import 'package:clinigoo_pro/app/router/app_router.dart';
import 'package:clinigoo_pro/app/router/routes.dart';
import 'package:clinigoo_pro/core/api/api_client.dart';
import 'package:clinigoo_pro/core/auth/models/auth_user.dart';
import 'package:clinigoo_pro/core/auth/models/login_request.dart';
import 'package:clinigoo_pro/core/auth/models/professional_register_request.dart';
import 'package:clinigoo_pro/core/auth/repositories/auth_repository.dart';
import 'package:clinigoo_pro/core/auth/state/auth_providers.dart';
import 'package:clinigoo_pro/core/auth/storage/token_storage.dart';
import 'package:clinigoo_pro/core/push/push_messaging.dart';
import 'package:clinigoo_pro/core/push/push_providers.dart';
import 'package:clinigoo_pro/features/notifications/presentation/pro_realtime_notification_overlay.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeMessaging implements PushMessaging {
  _FakeMessaging(this.launchData);

  final Map<String, dynamic> launchData;

  @override
  Future<void> requestPermission() async {}

  @override
  Future<String?> getToken() async => 'token';

  @override
  Future<void> deleteToken() async {}

  @override
  Stream<String> get tokenRefreshes => const Stream.empty();

  @override
  Stream<Map<String, dynamic>> get foregroundMessages => const Stream.empty();

  @override
  Stream<Map<String, dynamic>> get openedMessages => const Stream.empty();

  @override
  Future<Map<String, dynamic>?> initialMessage() async => launchData;
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this._dio) : super(TokenStorage());

  final Dio _dio;

  @override
  Dio get dio => _dio;
}

class _FakeAuthRepository implements AuthRepository {
  AuthUser? user;

  @override
  Future<AuthUser?> me() async => user;

  @override
  Future<AuthUser> login(LoginRequest request) async =>
      user = AuthUser.fromJson({'id': 42, 'name': 'Test Pro'});

  @override
  Future<AuthUser> register(ProfessionalRegisterRequest request) =>
      throw UnimplementedError();

  @override
  Future<void> verifyEmail({required String email, required String code}) =>
      throw UnimplementedError();

  @override
  Future<void> resendVerificationEmail({required String email}) =>
      throw UnimplementedError();

  @override
  Future<bool> checkEmailVerified({required String email}) =>
      throw UnimplementedError();

  @override
  Future<void> logout() async {}
}

/// Accepts every request and records it.
Dio _recordingDio(List<String> requests) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        requests.add('${options.method} ${options.path}');
        handler.resolve(
          Response(requestOptions: options, data: <String, dynamic>{}),
        );
      },
    ),
  );

void main() {
  late List<String> requests;
  late GoRouter router;
  late ProviderContainer container;

  Future<void> launchFrom(WidgetTester tester, String recipientId) async {
    requests = [];
    router = GoRouter(
      initialLocation: AppRoutes.splash,
      routes: [
        for (final path in [
          AppRoutes.splash,
          '/home',
          '/visits/:id/chat',
        ])
          GoRoute(path: path, builder: (_, state) => Text(state.uri.path)),
      ],
    );
    container = ProviderContainer(
      overrides: [
        appRouterProvider.overrideWithValue(router),
        apiClientProvider.overrideWithValue(
          _FakeApiClient(_recordingDio(requests)),
        ),
        authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        pushMessagingProvider.overrideWithValue(
          _FakeMessaging({
            'notification_id': '5',
            'user_id': recipientId,
            'type': 'message',
            'visit_id': '7',
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => ProRealtimeNotificationOverlay(child: child!),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('a push that launched the app opens its screen after sign-in',
      (tester) async {
    await launchFrom(tester, '42');
    expect(find.text(AppRoutes.splash), findsOneWidget);

    await container.read(authControllerProvider.notifier).login('a', 'b');
    await tester.pumpAndSettle();
    expect(find.text(AppRoutes.splash), findsOneWidget);

    router.go('/home');
    await tester.pumpAndSettle();

    expect(find.text(AppRoutes.visitChatOf(7)), findsOneWidget);
    expect(
      requests,
      containsAll(['POST /api/device-tokens', 'PATCH /api/notifications/5']),
    );
  });

  testWidgets('a push sent to another account is ignored', (tester) async {
    await launchFrom(tester, '43');
    await container.read(authControllerProvider.notifier).login('a', 'b');
    router.go('/home');
    await tester.pumpAndSettle();

    expect(find.text('/home'), findsOneWidget);
    expect(requests, isNot(contains('PATCH /api/notifications/5')));
  });
}
