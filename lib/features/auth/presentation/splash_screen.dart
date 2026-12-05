import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/auth/state/auth_controller.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../../registration/state/registration_controller.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  void _routeForAuthenticated(Authenticated authState) {
    if (_navigated || !mounted) return;
    _navigated = true;

    if (!authState.user.emailVerified) {
      final email = authState.user.email;
      ref
          .read(registrationControllerProvider.notifier)
          .updateCredentials(email: email);
      if (email.isNotEmpty) {
        ref
            .read(authControllerProvider.notifier)
            .resendVerificationEmail(email: email)
            .catchError((_) {});
      }
      context.go(AppRoutes.verifyEmail);
      return;
    }

    if (authState.user.isValidated && !authState.user.hasSubscription) {
      context.go(AppRoutes.subscriptionPlans);
      return;
    }

    context.go(AppRoutes.dashboard);
  }

  Future<void> _checkAuth() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted || _navigated) return;

    final authState = ref.read(authControllerProvider);
    if (authState is Authenticated) {
      _routeForAuthenticated(authState);
    } else if (authState is Unauthenticated || authState is AuthError) {
      _navigated = true;
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (_, next) {
      if (next is Authenticated) {
        _routeForAuthenticated(next);
      } else if (next is Unauthenticated && !_navigated) {
        // Wait for minimum splash delay via _checkAuth
      }
    });

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              'assets/svg/logo-long.svg',
              height: 48,
              fit: BoxFit.contain,
              placeholderBuilder: (_) => Image.asset(
                'assets/images/logo.png',
                height: 48,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
