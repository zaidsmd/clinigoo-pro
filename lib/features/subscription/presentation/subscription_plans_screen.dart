import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/auth/state/auth_controller.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/app_button.dart';
import '../domain/subscription_plan.dart';
import '../state/subscription_providers.dart';

class SubscriptionPlansScreen extends ConsumerStatefulWidget {
  const SubscriptionPlansScreen({super.key});

  @override
  ConsumerState<SubscriptionPlansScreen> createState() =>
      _SubscriptionPlansScreenState();
}

class _SubscriptionPlansScreenState
    extends ConsumerState<SubscriptionPlansScreen> {
  String _selectedDuration = 'month'; // 'month', '3_months', 'year'
  int? _selectedPlanId;
  bool _submitting = false;
  String? _errorMessage;

  static const _durations = [
    (key: 'month', label: '1 mois'),
    (key: '3_months', label: '3 mois'),
    (key: 'year', label: '1 an'),
  ];

  String _formatPrice(double price) {
    if (price <= 0) return 'Gratuit';
    final intVal = price.toInt();
    final formatted = price == intVal ? '$intVal' : price.toStringAsFixed(2);
    return '$formatted MAD';
  }

  String _durationSuffix(String duration) {
    return switch (duration) {
      '3_months' => '/ 3 mois',
      'year' => '/ an',
      _ => '/ mois',
    };
  }

  Future<void> _confirmSubscription(List<SubscriptionPlan> plans) async {
    if (_selectedPlanId == null && plans.isNotEmpty) {
      _selectedPlanId = plans.first.id;
    }
    final planId = _selectedPlanId;
    if (planId == null) return;

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(subscriptionRepositoryProvider).subscribe(
            planId: planId,
            duration: _selectedDuration,
          );
      await ref.read(authControllerProvider.notifier).checkAuthStatus();
      if (!mounted) return;
      context.go(AppRoutes.dashboard);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Impossible d’activer cet abonnement.',
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final plansAsync = ref.watch(subscriptionPlansProvider);
    final authState = ref.watch(authControllerProvider);
    final user = authState is Authenticated ? authState.user : null;
    final canGoBack = user?.hasActiveSubscription == true;
    final subStatus = user?.subscriptionStatus;

    return PopScope(
      canPop: canGoBack,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          automaticallyImplyLeading: false,
          leading: canGoBack
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRoutes.dashboard),
                )
              : null,
          title: const Text(
            'Plans d\'abonnement',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          actions: [
            IconButton(
              tooltip: 'Actualiser',
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppColors.primaryDark,
              ),
              onPressed: () async {
                ref.invalidate(subscriptionPlansProvider);
                await ref
                    .read(authControllerProvider.notifier)
                    .checkAuthStatus();
              },
            ),
            IconButton(
              tooltip: 'Déconnexion',
              icon: const Icon(Icons.logout_rounded, color: AppColors.error),
              onPressed: () async {
                await ref.read(authControllerProvider.notifier).logout();
                if (context.mounted) context.go(AppRoutes.login);
              },
            ),
          ],
        ),
        body: SafeArea(
          child: plansAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (err, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 56,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Impossible de charger les plans',
                  style: AppTextStyles.h3,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  err.toString(),
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Réessayer',
                  icon: Icons.refresh_rounded,
                  onPressed: () => ref.invalidate(subscriptionPlansProvider),
                ),
              ],
            ),
          ),
          data: (plans) {
            if (plans.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.workspace_premium_outlined,
                      size: 56,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Aucun plan disponible pour le moment.',
                      style: AppTextStyles.h3,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Un abonnement actif est requis pour accéder à votre espace professionnel. Veuillez réessayer ou contacter le support.',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: 'Actualiser les plans',
                      icon: Icons.refresh_rounded,
                      onPressed: () =>
                          ref.invalidate(subscriptionPlansProvider),
                    ),
                  ],
                ),
              );
            }

            final effectiveSelectedId = _selectedPlanId ??
                (plans.length >= 2 ? plans[1].id : plans.first.id);
            if (_selectedPlanId == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _selectedPlanId == null) {
                  setState(() => _selectedPlanId = effectiveSelectedId);
                }
              });
            }

            final maxYearDiscount = plans
                .map((p) => p.discountForDuration('year'))
                .fold<int>(0, (prev, el) => el > prev ? el : prev);

            return Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(subscriptionPlansProvider);
                      await ref
                          .read(subscriptionPlansProvider.future)
                          .then((_) {}, onError: (_) {});
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.lg,
                        AppSpacing.lg,
                        AppSpacing.xl,
                      ),
                      children: [
                        if (subStatus == 'expired' ||
                            subStatus == 'suspended' ||
                            subStatus == 'cancelled') ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: AppSpacing.md),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.warningContainer,
                              borderRadius: AppRadius.md,
                              border: Border.all(
                                color: AppColors.warning.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppColors.onWarningContainer,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    subStatus == 'expired'
                                        ? 'Votre abonnement a expiré. Choisissez un plan ci-dessous pour réactiver immédiatement votre accès.'
                                        : subStatus == 'suspended'
                                            ? 'Votre abonnement est suspendu. Choisissez un plan ou contactez l\'administration pour réactiver votre accès.'
                                            : 'Votre abonnement a été annulé. Choisissez un plan ci-dessous pour continuer à utiliser Clinigoo Pro.',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.onWarningContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        // Header badge
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer
                                  .withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 16,
                                  color: AppColors.primaryDark,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Abonnement Professionnel',
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Choisissez votre formule',
                          style: AppTextStyles.h1,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sélectionnez le plan et la durée de paiement adaptés à votre activité.',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Duration segmented switcher (1 mois | 3 mois | 1 an)
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF3F8),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: _durations.map((d) {
                              final selected = _selectedDuration == d.key;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedDuration = d.key),
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? Colors.white
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(11),
                                      boxShadow: selected
                                          ? const [
                                              BoxShadow(
                                                color: Color(0x140F172A),
                                                blurRadius: 8,
                                                offset: Offset(0, 2),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          d.label,
                                          style:
                                              AppTextStyles.labelMedium.copyWith(
                                            color: selected
                                                ? AppColors.primaryDark
                                                : AppColors.textSecondary,
                                            fontWeight: selected
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                          ),
                                        ),
                                        if (d.key == 'year' &&
                                            maxYearDiscount > 0) ...[
                                          const SizedBox(width: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.success,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '-$maxYearDiscount%',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            margin:
                                const EdgeInsets.only(bottom: AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.errorContainer,
                              borderRadius: AppRadius.sm,
                              border: Border.all(color: AppColors.error),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: AppColors.errorDark),
                            ),
                          ),
                        ],

                        // Plan Cards
                        for (final plan in plans) ...[
                          _PlanCard(
                            plan: plan,
                            duration: _selectedDuration,
                            selected: plan.id == effectiveSelectedId,
                            priceText: _formatPrice(
                              plan.priceForDuration(_selectedDuration),
                            ),
                            durationSuffix: _durationSuffix(_selectedDuration),
                            onTap: () =>
                                setState(() => _selectedPlanId = plan.id),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ],
                    ),
                  ),
                ),

                // Sticky Bottom CTA
                Container(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md + MediaQuery.paddingOf(context).bottom,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
                  ),
                  child: AppButton(
                    label: 'Confirmer mon abonnement',
                    icon: Icons.check_circle_outline_rounded,
                    isLoading: _submitting,
                    onPressed: () => _confirmSubscription(plans),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.duration,
    required this.selected,
    required this.priceText,
    required this.durationSuffix,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final String duration;
  final bool selected;
  final String priceText;
  final String durationSuffix;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final price = plan.priceForDuration(duration);
    final discount = plan.discountForDuration(duration);
    final monthlyEq = plan.monthlyEquivalentFor(duration);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryContainer.withValues(alpha: 0.22)
              : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE2E8F0),
            width: selected ? 2.2 : 1.2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.14),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [
                  BoxShadow(
                    color: Color(0x080F172A),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              plan.name,
                              style: AppTextStyles.h3.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (discount > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.successContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '-$discount%',
                                style: const TextStyle(
                                  color: AppColors.success,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (plan.description != null &&
                          plan.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          plan.description!,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? AppColors.primary : Colors.transparent,
                    border: Border.all(
                      color:
                          selected ? AppColors.primary : const Color(0xFFCBD5E1),
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Price Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  priceText,
                  style: AppTextStyles.h2.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (price > 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    durationSuffix,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
            if (price > 0 && duration != 'month') ...[
              const SizedBox(height: 2),
              Text(
                'Soit ${monthlyEq.round()} MAD / mois',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],

            if (plan.features.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              const SizedBox(height: AppSpacing.md),
              for (final feat in plan.features) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 17,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          feat,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
