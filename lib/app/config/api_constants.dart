abstract final class ApiConstants {
  /// Base API URL. Configured via `.env` (`API_BASE_URL`) or `--dart-define=API_BASE_URL=...`
  static const String defaultBaseUrl = 'https://clinigoo-back.smadizaid.com/';

  /// Base Web URL. Configured via `.env` (`WEB_BASE_URL`) or `--dart-define=WEB_BASE_URL=...`
  static const String defaultWebBaseUrl = 'https://clinigoo-web.smadizaid.com';

  /// Web login page path where professionals authenticate to upload documents.
  static const String webLoginPath = '/login';

  // Auth endpoints
  static const String login = '/api/auth/login';
  static const String register = '/api/auth/register';
  static const String logout = '/api/auth/logout';
  static const String me = '/api/auth/me';
  static const String refresh = '/api/auth/refresh';

  // Professions & Services
  static const String professions = '/api/professions';
  static const String services = '/api/services';
  static const String professionalDossier = '/api/professional/dossier';
  static const String professionalProfile = '/api/professional/profile';
  static const String professionalLocation = '/api/professional/location';
  static const String verifyEmail = '/api/professional/verify-email';
  static const String resendVerification =
      '/api/professional/resend-verification';
  static const String verificationStatus =
      '/api/professional/verification-status';
  static const String subscriptionPlans = '/api/subscription-plans';
  static const String professionalSubscribe = '/api/professional/subscribe';
  static const String professionalDashboard = '/api/professional/dashboard';
  static const String professionalCareRequests =
      '/api/professional/care-requests';
  static const String professionalVisits = '/api/professional/visits';
  static String visitMessages(int visitId) => '/api/visits/$visitId/messages';
  static String visitReview(int visitId) => '/api/visits/$visitId/review';
  static const String notifications = '/api/notifications';
  static const String deviceTokens = '/api/device-tokens';
  static const String realtimeConfig = '/api/realtime/config';
  static const String broadcastingAuth = '/api/broadcasting/auth';
}
