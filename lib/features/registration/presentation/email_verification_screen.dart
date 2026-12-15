import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/auth/state/auth_controller.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/otp_code_input.dart';
import '../state/registration_controller.dart';

class EmailVerificationScreen extends ConsumerStatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  ConsumerState<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState
    extends ConsumerState<EmailVerificationScreen> {
  String _otpCode = '';
  OtpInputStatus _otpStatus = OtpInputStatus.idle;
  bool _isVerifying = false;
  bool _isCheckingStatus = false;
  bool _isResending = false;
  String? _errorMessage;
  int _resendCooldown = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _resendCooldown = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  String _resolvedEmail() {
    final authState = ref.read(authControllerProvider);
    if (authState is Authenticated && authState.user.email.isNotEmpty) {
      return authState.user.email;
    }
    return ref.read(registrationControllerProvider).email.trim();
  }

  Future<void> _navigateAfterVerified() async {
    await Future.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    final authState = ref.read(authControllerProvider);
    if (authState is Authenticated) {
      context.go(AppRoutes.registerSuccess);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Adresse email vérifiée ! Vous pouvez maintenant vous connecter.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      context.go(AppRoutes.login);
    }
  }

  Future<void> _verifyCode([String? overrideCode]) async {
    FocusScope.of(context).unfocus();
    final code = (overrideCode ?? _otpCode).replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) {
      setState(() {
        _otpStatus = OtpInputStatus.error;
        _errorMessage = 'Veuillez saisir le code à 6 chiffres.';
      });
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
      _otpStatus = OtpInputStatus.idle;
    });

    try {
      await ref.read(authControllerProvider.notifier).verifyEmail(
            email: _resolvedEmail(),
            code: code,
          );
      if (!mounted) return;
      setState(() => _otpStatus = OtpInputStatus.valid);
      await _navigateAfterVerified();
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _otpStatus = OtpInputStatus.error;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _otpStatus = OtpInputStatus.error;
        _errorMessage = 'Code de vérification invalide ou expiré.';
      });
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  Future<void> _resendCode() async {
    if (_resendCooldown > 0 || _isResending) return;
    setState(() {
      _isResending = true;
      _errorMessage = null;
      _otpStatus = OtpInputStatus.idle;
    });

    try {
      await ref
          .read(authControllerProvider.notifier)
          .resendVerificationEmail(email: _resolvedEmail());
      if (!mounted) return;
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Un nouveau code de vérification a été envoyé.'),
          backgroundColor: AppColors.success,
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Impossible de renvoyer le code.');
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  Future<void> _checkAlreadyVerified() async {
    if (_isCheckingStatus) return;
    setState(() {
      _isCheckingStatus = true;
      _errorMessage = null;
    });

    try {
      final verified = await ref
          .read(authControllerProvider.notifier)
          .checkEmailVerified(email: _resolvedEmail());
      if (!mounted) return;
      if (verified) {
        setState(() => _otpStatus = OtpInputStatus.valid);
        await _navigateAfterVerified();
      } else {
        setState(() {
          _otpStatus = OtpInputStatus.error;
          _errorMessage =
              'Votre adresse email n’est pas encore vérifiée. Veuillez cliquer sur le lien reçu par email ou saisir le code OTP.';
        });
      }
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() =>
          _errorMessage = 'Impossible de vérifier le statut de votre email.');
    } finally {
      if (mounted) {
        setState(() => _isCheckingStatus = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = _resolvedEmail();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.xl),
              Center(
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.mark_email_read_outlined,
                    color: AppColors.primaryDark,
                    size: 42,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'Vérifiez votre email',
                style: AppTextStyles.h1,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Nous avons envoyé un code de vérification à 6 chiffres et un lien d’activation à :',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                email.isNotEmpty ? email : 'votre adresse email',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),
              OtpCodeInput(
                status: _otpStatus,
                enabled: !_isVerifying,
                autoFocus: true,
                onChanged: (val) {
                  setState(() {
                    _otpCode = val;
                    if (_errorMessage != null) _errorMessage = null;
                    if (_otpStatus != OtpInputStatus.idle) {
                      _otpStatus = OtpInputStatus.idle;
                    }
                  });
                },
                onCompleted: (code) => _verifyCode(code),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _errorMessage!,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Vérifier mon email',
                icon: Icons.verified_outlined,
                isLoading: _isVerifying,
                onPressed: _verifyCode,
              ),
              const SizedBox(height: AppSpacing.md),
              TextButton(
                onPressed:
                    (_resendCooldown > 0 || _isResending) ? null : _resendCode,
                child: Text(
                  _isResending
                      ? 'Envoi en cours...'
                      : _resendCooldown > 0
                          ? 'Renvoyer le code dans ${_resendCooldown}s'
                          : 'Vous n’avez pas reçu le code ? Renvoyer',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: (_resendCooldown > 0 || _isResending)
                        ? AppColors.textSecondary
                        : AppColors.primaryDark,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: _isCheckingStatus ? null : _checkAlreadyVerified,
                child: Text(
                  _isCheckingStatus
                      ? 'Vérification du statut en cours...'
                      : 'Déjà vérifié via le lien email ? Continuer',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
