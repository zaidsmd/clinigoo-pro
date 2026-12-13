import '../../app/config/app_config.dart';

/// Resolves a stored avatar value to a loadable URL.
///
/// The backend may return a full URL (built from its `APP_URL`, which can
/// point to localhost in development), a `/storage/...` path, or a bare
/// storage path such as `professional_avatars/1/photo.jpg`. On a real
/// device only the API base URL is reachable, so relative paths are
/// prefixed with it and localhost hosts are remapped onto it.
String? resolveAvatarUrl(String? url, {String? baseUrl}) {
  if (url == null || url.trim().isEmpty) return null;
  final value = url.trim();

  var base = (baseUrl ?? AppConfig.baseUrl).replaceAll(RegExp(r'/+$'), '');
  if (base.endsWith('/api')) {
    base = base.substring(0, base.length - 4);
  }

  if (value.startsWith('http://') || value.startsWith('https://')) {
    final uri = Uri.tryParse(value);
    final baseUri = Uri.tryParse(base);
    const localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
    if (uri != null && baseUri != null && localHosts.contains(uri.host)) {
      return baseUri
          .replace(path: uri.path, query: uri.query.isEmpty ? null : uri.query)
          .toString();
    }
    return value;
  }

  if (value.startsWith('/storage/')) return '$base$value';
  if (value.startsWith('storage/')) return '$base/$value';
  return '$base/storage/${value.replaceFirst(RegExp(r'^/+'), '')}';
}
