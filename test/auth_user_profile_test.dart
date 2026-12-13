import 'package:clinigoo_pro/core/auth/models/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthUser profile fields', () {
    test(
      'parses bio, avatar and pending changes from professional_profile',
      () {
        final user = AuthUser.fromJson({
          'id': 42,
          'email': 'salma@clinigoo.test',
          'type': 'professional',
          'professional_profile': {
            'first_name': 'Salma',
            'last_name': 'Berrada',
            'status': 'validated',
            'bio': 'Infirmière depuis 10 ans.',
            'avatar_url': 'https://example.com/storage/avatar.jpg',
            'pending_data': {
              'bio': 'Nouvelle biographie en attente.',
              'avatar_url': 'https://example.com/storage/pending.jpg',
            },
          },
        });

        expect(user.bio, 'Infirmière depuis 10 ans.');
        expect(user.avatarUrl, 'https://example.com/storage/avatar.jpg');
        expect(user.hasPendingChanges, isTrue);
        expect(user.pendingBio, 'Nouvelle biographie en attente.');
        expect(
          user.pendingAvatarUrl,
          'https://example.com/storage/pending.jpg',
        );
        expect(user.isValidated, isTrue);
      },
    );

    test('has no pending changes when pending_data is absent', () {
      final user = AuthUser.fromJson({
        'id': 7,
        'email': 'omar@clinigoo.test',
        'type': 'professional',
        'professional_profile': {
          'first_name': 'Omar',
          'last_name': 'Alaoui',
          'status': 'draft',
          'bio': 'Bio initiale.',
        },
      });

      expect(user.bio, 'Bio initiale.');
      expect(user.avatarUrl, isNull);
      expect(user.hasPendingChanges, isFalse);
      expect(user.pendingBio, isNull);
    });
  });
}
