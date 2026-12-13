import 'package:clinigoo_pro/core/utils/avatar_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const base = 'https://clinigoo-back.smadizaid.com';

  group('resolveAvatarUrl', () {
    test('returns null for null or empty values', () {
      expect(resolveAvatarUrl(null, baseUrl: base), isNull);
      expect(resolveAvatarUrl('  ', baseUrl: base), isNull);
    });

    test('prefixes bare storage paths with the API base URL', () {
      expect(
        resolveAvatarUrl('professional_avatars/1/photo.jpg', baseUrl: base),
        '$base/storage/professional_avatars/1/photo.jpg',
      );
    });

    test('prefixes /storage paths with the API base URL', () {
      expect(
        resolveAvatarUrl(
          '/storage/professional_avatars/1/photo.jpg',
          baseUrl: base,
        ),
        '$base/storage/professional_avatars/1/photo.jpg',
      );
    });

    test('remaps localhost URLs onto the API base host', () {
      expect(
        resolveAvatarUrl(
          'http://localhost:8000/storage/professional_avatars/1/photo.jpg',
          baseUrl: base,
        ),
        '$base/storage/professional_avatars/1/photo.jpg',
      );
    });

    test('keeps external URLs unchanged', () {
      expect(
        resolveAvatarUrl('https://cdn.example.com/photo.jpg', baseUrl: base),
        'https://cdn.example.com/photo.jpg',
      );
    });

    test('strips a trailing /api from the base URL', () {
      expect(
        resolveAvatarUrl(
          'professional_avatars/1/photo.jpg',
          baseUrl: '$base/api/',
        ),
        '$base/storage/professional_avatars/1/photo.jpg',
      );
    });
  });
}
