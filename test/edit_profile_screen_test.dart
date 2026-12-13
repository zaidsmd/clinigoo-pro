import 'package:clinigoo_pro/core/api/api_client.dart';
import 'package:clinigoo_pro/core/auth/models/auth_user.dart';
import 'package:clinigoo_pro/core/auth/models/login_request.dart';
import 'package:clinigoo_pro/core/auth/models/professional_register_request.dart';
import 'package:clinigoo_pro/core/auth/repositories/auth_repository.dart';
import 'package:clinigoo_pro/core/auth/state/auth_controller.dart';
import 'package:clinigoo_pro/core/auth/state/auth_providers.dart';
import 'package:clinigoo_pro/core/auth/storage/token_storage.dart';
import 'package:clinigoo_pro/features/profile/data/professional_profile_repository.dart';
import 'package:clinigoo_pro/features/profile/domain/profile_update_result.dart';
import 'package:clinigoo_pro/core/widgets/app_button.dart';
import 'package:clinigoo_pro/features/profile/presentation/edit_profile_screen.dart';
import 'package:clinigoo_pro/features/profile/state/professional_profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this._user);

  final AuthUser _user;

  @override
  Future<AuthUser?> me() async => _user;

  @override
  Future<AuthUser> login(LoginRequest request) => throw UnimplementedError();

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

class _FakeAuthController extends AuthController {
  _FakeAuthController(AuthUser user) : super(_FakeAuthRepository(user)) {
    state = Authenticated(user);
  }
}

class _FakeProfileRepository extends ProfessionalProfileRepository {
  _FakeProfileRepository() : super(apiClient: ApiClient(TokenStorage()));

  String? submittedBio;
  bool submittedAvatar = false;

  @override
  Future<ProfileUpdateResult> submitProfileChanges({
    String? bio,
    avatarFile,
  }) async {
    submittedBio = bio;
    submittedAvatar = avatarFile != null;
    return const ProfileUpdateResult(
      message: 'Vos modifications ont été soumises.',
      isPendingVerification: true,
    );
  }
}

void main() {
  testWidgets(
    'EditProfileScreen shows current bio, approval notice and enables submit after editing bio',
    (tester) async {
      const user = AuthUser(
        id: '42',
        email: 'salma@clinigoo.test',
        firstName: 'Salma',
        lastName: 'Berrada',
        role: 'professional',
        status: 'validated',
        bio: 'Ancienne biographie.',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              (ref) => _FakeAuthController(user),
            ),
            professionalProfileRepositoryProvider.overrideWithValue(
              _FakeProfileRepository(),
            ),
          ],
          child: const MaterialApp(home: EditProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Modifier mon profil'), findsOneWidget);
      expect(find.text('Ancienne biographie.'), findsOneWidget);
      expect(find.text('Validation administrative requise'), findsOneWidget);
      expect(find.text('Soumettre pour validation'), findsOneWidget);

      // No changes yet: submit stays disabled.
      expect(
        tester.widget<AppButton>(find.byType(AppButton)).isDisabled,
        isTrue,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Ancienne biographie.'),
        'Nouvelle biographie.',
      );
      await tester.pump();

      // Bio changed: submit becomes enabled.
      expect(
        tester.widget<AppButton>(find.byType(AppButton)).isDisabled,
        isFalse,
      );
    },
  );
}
