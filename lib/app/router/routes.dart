abstract final class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String registerTerms = '/register/terms';
  static const String register = '/register';
  static const String verifyEmail = '/register/verify-email';
  static const String subscriptionPlans = '/subscription/plans';
  static const String registerSuccess = '/register/success';
  static const String dashboard = '/dashboard';
  static const String editProfile = '/profile/edit';
  static const String careRequestDetail = '/care-requests/:id';
  static String careRequestDetailOf(int id) => '/care-requests/$id';
  static const String visitDetail = '/visits/:id';
  static String visitDetailOf(int id) => '/visits/$id';
  static const String visitChat = '/visits/:id/chat';
  static String visitChatOf(int id) => '/visits/$id/chat';
  static const String notifications = '/notifications';
}
