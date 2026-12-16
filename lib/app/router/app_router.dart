import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/state/auth_controller.dart';
import '../../core/auth/state/auth_providers.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/care_requests/presentation/pro_care_request_detail_screen.dart';
import '../../features/dashboard/presentation/professional_dashboard_screen.dart';
import '../../features/notifications/presentation/pro_notifications_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/registration/presentation/email_verification_screen.dart';
import '../../features/registration/presentation/professional_registration_screen.dart';
import '../../features/registration/presentation/registration_success_screen.dart';
import '../../features/registration/presentation/terms_acceptance_screen.dart';
import '../../features/subscription/presentation/subscription_plans_screen.dart';
import '../../features/visits/presentation/pro_visit_detail_screen.dart';
import '../../features/visits/presentation/visit_chat_screen.dart';
import 'routes.dart';

class _RouterAuthRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterAuthRefreshNotifier();
  ref.listen<AuthState>(authControllerProvider, (_, _) {
    refreshNotifier.notify();
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      const publicRoutes = {
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.registerTerms,
        AppRoutes.register,
        AppRoutes.verifyEmail,
      };

      final isProtected = !publicRoutes.contains(location);

      if (authState is AuthInitial) {
        return isProtected ? AppRoutes.splash : null;
      }

      if (authState is AuthLoading) {
        return isProtected ? AppRoutes.login : null;
      }

      if (authState is Unauthenticated || authState is AuthError) {
        return isProtected ? AppRoutes.login : null;
      }

      if (authState is Authenticated) {
        final user = authState.user;
        final activeVisitId = user.activeInProgressVisitId;
        if (activeVisitId != null &&
            user.emailVerified &&
            (!user.isValidated || user.hasSubscription)) {
          final activeVisitPath = AppRoutes.visitDetailOf(activeVisitId);
          final activeChatPath = AppRoutes.visitChatOf(activeVisitId);
          final currentPath = state.uri.path;
          if (currentPath != activeVisitPath && currentPath != activeChatPath) {
            return activeVisitPath;
          }
          return null;
        }
        if (location == AppRoutes.dashboard ||
            location.startsWith('/care-requests') ||
            location.startsWith('/visits')) {
          if (!user.emailVerified) {
            return AppRoutes.verifyEmail;
          }
          if (user.isValidated && !user.hasSubscription) {
            return AppRoutes.subscriptionPlans;
          }
        }
        if (location == AppRoutes.login) {
          if (!user.emailVerified) return AppRoutes.verifyEmail;
          if (user.isValidated && !user.hasSubscription) {
            return AppRoutes.subscriptionPlans;
          }
          return AppRoutes.dashboard;
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.registerTerms,
        builder: (context, state) => const TermsAcceptanceScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const ProfessionalRegistrationScreen(),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) => const EmailVerificationScreen(),
      ),
      GoRoute(
        path: AppRoutes.subscriptionPlans,
        builder: (context, state) => const SubscriptionPlansScreen(),
      ),
      GoRoute(
        path: AppRoutes.registerSuccess,
        builder: (context, state) => const RegistrationSuccessScreen(),
      ),
      GoRoute(
        path: AppRoutes.dashboard,
        builder: (context, state) => const ProfessionalDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.careRequestDetail,
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '0') ?? 0;
          return ProCareRequestDetailScreen(careRequestId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.visitDetail,
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '0') ?? 0;
          return ProVisitDetailScreen(visitId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.visitChat,
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '0') ?? 0;
          return VisitChatScreen(visitId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => const ProNotificationsScreen(),
      ),
    ],
  );
});
