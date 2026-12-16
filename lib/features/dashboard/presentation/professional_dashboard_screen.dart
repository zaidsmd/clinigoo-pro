import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/config/app_config.dart';
import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/auth/models/auth_user.dart';
import '../../../core/auth/state/auth_controller.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../care_requests/presentation/pro_care_requests_screen.dart';
import '../../care_requests/presentation/pro_home_tab.dart';
import '../../care_requests/state/pro_care_request_providers.dart';
import '../../visits/presentation/pro_visits_screen.dart';
import '../../visits/state/pro_visit_providers.dart';
import '../domain/document_checklist_item.dart';
import '../state/dashboard_providers.dart';

class ProfessionalDashboardScreen extends ConsumerStatefulWidget {
  const ProfessionalDashboardScreen({super.key, this.onLaunchWebLogin});

  final Future<bool> Function(Uri uri)? onLaunchWebLogin;

  @override
  ConsumerState<ProfessionalDashboardScreen> createState() =>
      _ProfessionalDashboardScreenState();
}

class _ProfessionalDashboardScreenState
    extends ConsumerState<ProfessionalDashboardScreen> {
  int _selectedTab = 0;
  final List<int> _tabHistory = <int>[];

  void _selectTab(int idx, {bool recordHistory = true}) {
    if (idx == _selectedTab) {
      if (idx == 0) {
        ref.invalidate(proDashboardProvider);
      } else if (idx == 1) {
        ref.invalidate(proCareRequestsProvider);
      } else if (idx == 2) {
        ref.invalidate(proVisitsProvider);
      }
      return;
    }
    if (idx == 0) {
      ref.invalidate(proDashboardProvider);
    } else if (idx == 1) {
      ref.invalidate(proCareRequestsProvider);
    } else if (idx == 2) {
      ref.invalidate(proVisitsProvider);
    }
    setState(() {
      if (recordHistory &&
          (_tabHistory.isEmpty || _tabHistory.last != _selectedTab)) {
        _tabHistory.add(_selectedTab);
      }
      _selectedTab = idx;
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(professionalDocumentChecklistProvider);
    ref.invalidate(proDashboardProvider);
    ref.invalidate(proCareRequestsProvider);
    ref.invalidate(proVisitsProvider);
    await ref
        .read(professionalDocumentChecklistProvider.future)
        .then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState is Authenticated ? authState.user : null;
    final checklistAsync = ref.watch(professionalDocumentChecklistProvider);

    final isValidated = user?.isValidated == true;

    final dossierBody = SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            isValidated ? 108 : AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProfileHeader(context, user),
              const SizedBox(height: AppSpacing.lg),
              _buildVerificationCard(context, user, checklistAsync),
              if (user?.isValidated == true) ...[
                const SizedBox(height: AppSpacing.lg),
                _buildSubscriptionCard(context, user),
              ],
              const SizedBox(height: AppSpacing.lg),
              _buildDetailsCard(context, user),
              const SizedBox(height: AppSpacing.lg),
              _buildActionsSection(context, user, checklistAsync),
            ],
          ),
        ),
      ),
    );

    return PopScope(
      canPop: !isValidated || _tabHistory.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _tabHistory.isEmpty) return;
        final previous = _tabHistory.removeLast();
        _selectTab(previous, recordHistory: false);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: SvgPicture.asset(
            'assets/svg/logo-long.svg',
            height: 80,
            fit: BoxFit.contain,
          ),
          actions: [
            Container(
              width: 42,
              height: 42,
              margin: const EdgeInsets.only(right: AppSpacing.md),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF3D3D3)),
              ),
              child: IconButton(
                icon: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.error,
                  size: 20,
                ),
                tooltip: 'Déconnexion',
                onPressed: () => _confirmLogout(context, ref),
              ),
            ),
          ],
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            isValidated && user != null
                ? IndexedStack(
                    index: _selectedTab,
                    children: [
                      ProHomeTab(
                        user: user,
                        onOpenCareRequests: () => _selectTab(1),
                      ),
                      const ProCareRequestsScreen(),
                      const ProVisitsScreen(),
                      dossierBody,
                    ],
                  )
                : dossierBody,
            if (isValidated)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _ProFloatingBottomNav(
                  currentIndex: _selectedTab,
                  onSelect: (idx) => _selectTab(idx),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _initialsFor(AuthUser? user) {
    final first = user?.firstName.trim() ?? '';
    final last = user?.lastName.trim() ?? '';
    if (first.isNotEmpty && last.isNotEmpty) {
      return '${first[0]}${last[0]}'.toUpperCase();
    }
    if (first.isNotEmpty) return first[0].toUpperCase();
    return 'P';
  }

  Widget _buildHeaderPill({
    required IconData icon,
    required String label,
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, AuthUser? user) {
    final cin = user?.cinNumber;
    final maskedCin = (cin != null && cin.length > 3)
        ? 'CIN ••••${cin.substring(cin.length - 3)}'
        : (cin != null && cin.isNotEmpty ? 'CIN $cin' : null);

    final displayName = user != null && user.fullName.isNotEmpty
        ? user.fullName
        : 'Professionnel de santé';
    final profession = user?.professionName?.trim().isNotEmpty == true
        ? user!.professionName!.trim()
        : 'Professionnel de santé';
    final city = user?.city?.trim();
    final bio = user?.bio?.trim();

    final (
      statusIcon,
      statusLabel,
      statusForeground,
    ) = user?.isValidated == true
        ? (Icons.verified_rounded, 'Compte vérifié', const Color(0xFF14623F))
        : user?.isPending == true
        ? (
            Icons.hourglass_top_rounded,
            'En examen',
            AppColors.onWarningContainer,
          )
        : user?.isRejected == true
        ? (
            Icons.error_outline_rounded,
            'À corriger',
            AppColors.onErrorContainer,
          )
        : (
            Icons.assignment_late_outlined,
            'Dossier incomplet',
            AppColors.onPrimaryContainer,
          );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.soft,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cover + avatar zone (132px: 88px gradient cover, avatar of 88px
          // overlapping it so its lower half sits in the white area below).
          Stack(
            children: [
              const Column(
                children: [
                  SizedBox(
                    height: 88,
                    width: double.infinity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Color(0xFF0E7C8C),
                            Color(0xFF0891A8),
                            Color(0xFF5CC8D9),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 44, width: double.infinity),
                ],
              ),
              Positioned(
                left: 16,
                top: 44,
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: AppShadows.soft,
                  ),
                  child: ProfileAvatar(
                    avatarUrl: user?.avatarUrl,
                    initials: _initialsFor(user),
                    radius: 40,
                    initialsStyle: AppTextStyles.h2.copyWith(
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: _buildHeaderPill(
                  icon: statusIcon,
                  label: statusLabel,
                  background: Colors.white.withValues(alpha: 0.92),
                  foreground: statusForeground,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: AppTextStyles.h3.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _buildHeaderPill(
                      icon: Icons.medical_services_outlined,
                      label: profession,
                      background: AppColors.primaryLight,
                      foreground: AppColors.onPrimaryContainer,
                    ),
                    if (maskedCin != null)
                      _buildHeaderPill(
                        icon: Icons.badge_outlined,
                        label: maskedCin,
                        background: const Color(0xFFF2F6F8),
                        foreground: const Color(0xFF6B8A93),
                      ),
                    if (user?.hasPendingChanges == true)
                      _buildHeaderPill(
                        icon: Icons.hourglass_top_rounded,
                        label: 'Modifications en attente',
                        background: AppColors.warningContainer,
                        foreground: AppColors.onWarningContainer,
                      ),
                  ],
                ),
                if (city != null && city.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: Color(0xFF6B8A93),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: const Color(0xFF6B8A93),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (bio != null && bio.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    bio,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: SizedBox(
              height: 48,
              child: FilledButton.tonal(
                onPressed: () => context.push(AppRoutes.editProfile),
                style: FilledButton.styleFrom(
                  foregroundColor: AppColors.primaryDark,
                  backgroundColor: AppColors.primaryLight,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Modifier mon profil et ma bio'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionCard(BuildContext context, AuthUser? user) {
    final planName = user?.subscriptionPlanName ?? 'Aucun abonnement';
    final isActive = user?.hasActiveSubscription == true;
    final durationLabel = switch (user?.subscriptionDuration) {
      '3_months' => '3 mois',
      'year' => '1 an',
      'month' => '1 mois',
      _ => null,
    };
    final expiresAt = user?.subscriptionExpiresAt;
    final expiryText = expiresAt != null
        ? '${expiresAt.day.toString().padLeft(2, '0')}/${expiresAt.month.toString().padLeft(2, '0')}/${expiresAt.year}'
        : null;

    // Progress through the current subscription period, derived from the
    // expiry date and the plan duration (the API does not expose the start).
    double? progress;
    String? remainingLabel;
    if (expiresAt != null) {
      final now = DateTime.now();
      final daysRemaining = expiresAt.difference(now).inDays;
      remainingLabel = daysRemaining > 1
          ? '$daysRemaining jours restants'
          : daysRemaining == 1
          ? '1 jour restant'
          : 'Expiré';
      final totalDays = switch (user?.subscriptionDuration) {
        '3_months' => 90,
        'year' => 365,
        'month' => 30,
        _ => null,
      };
      if (totalDays != null) {
        progress = (1 - daysRemaining / totalDays).clamp(0.0, 1.0);
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isActive
              ? const Color(0xFFD6EEF3)
              : AppColors.warning.withValues(alpha: 0.5),
        ),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F6F9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.star_rounded,
                  color: Color(0xFF0B6E7E),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mon abonnement',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: const Color(0xFF6B8A93),
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      durationLabel != null
                          ? '$planName • $durationLabel'
                          : planName,
                      style: AppTextStyles.h4.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? const Color(0xFFE3F7EE)
                      : AppColors.warningContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isActive ? 'Actif' : 'Inactif',
                  style: TextStyle(
                    color: isActive
                        ? const Color(0xFF13734A)
                        : AppColors.onWarningContainer,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (expiryText != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Valable jusqu\'au $expiryText',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: const Color(0xFF5B7C84),
                      fontSize: 12,
                    ),
                  ),
                ),
                if (remainingLabel != null)
                  Text(
                    remainingLabel,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: const Color(0xFF0B6E7E),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 8,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Color(0xFFE6F0F3)),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: progress,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF0891A8), Color(0xFF5CC8D9)],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: FilledButton.tonal(
              onPressed: () => context.push(AppRoutes.subscriptionPlans),
              style: FilledButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                backgroundColor: AppColors.primaryLight,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(
                isActive ? 'Changer ou renouveler' : 'Activer un abonnement',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _verificationShell({
    required Color background,
    required Color borderColor,
    required IconData icon,
    required Color iconBackground,
    required Color iconForeground,
    required String title,
    required Color titleColor,
    required String message,
    required Color messageColor,
    Widget? action,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 20, color: iconForeground),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontSize: 12.5,
                        height: 1.4,
                        color: messageColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ],
      ),
    );
  }

  Widget _buildVerificationCard(
    BuildContext context,
    AuthUser? user,
    AsyncValue<List<DocumentChecklistItem>> checklistAsync,
  ) {
    if (user?.isValidated == true) {
      return _verificationShell(
        background: const Color(0xFFEEF9F3),
        borderColor: const Color(0xFFBFE8D2),
        icon: Icons.check_rounded,
        iconBackground: const Color(0xFF1F9D63),
        iconForeground: Colors.white,
        title: 'Compte vérifié et actif',
        titleColor: const Color(0xFF14623F),
        message: 'Vous pouvez recevoir des demandes de soins.',
        messageColor: const Color(0xFF3B7A5C),
      );
    }

    if (user?.isPending == true) {
      return _verificationShell(
        background: AppColors.warningContainer.withValues(alpha: 0.5),
        borderColor: AppColors.warning.withValues(alpha: 0.5),
        icon: Icons.pending_actions_rounded,
        iconBackground: Colors.white.withValues(alpha: 0.65),
        iconForeground: AppColors.onWarningContainer,
        title: 'Dossier en cours d’examen',
        titleColor: AppColors.onWarningContainer,
        message: 'Vos pièces ont été transmises et sont en cours de validation par notre service médical.',
        messageColor: AppColors.onWarningContainer,
      );
    }

    if (user?.isRejected == true) {
      return _verificationShell(
        background: AppColors.errorContainer.withValues(alpha: 0.5),
        borderColor: AppColors.error.withValues(alpha: 0.5),
        icon: Icons.error_outline_rounded,
        iconBackground: Colors.white.withValues(alpha: 0.65),
        iconForeground: AppColors.onErrorContainer,
        title: 'Dossier à corriger',
        titleColor: AppColors.onErrorContainer,
        message: 'Certaines pièces justificatives nécessitent une correction pour valider votre compte.',
        messageColor: AppColors.onErrorContainer,
        action: TextButton.icon(
          onPressed: () => _showDocumentsSheet(context, user),
          icon: const Icon(Icons.upload_file_rounded, size: 18),
          label: const Text('Mettre à jour mes pièces'),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.onErrorContainer,
          ),
        ),
      );
    }

    // Default: isDraft (account created, documents not yet submitted)
    final requiredNames =
        checklistAsync.valueOrNull
            ?.where((doc) => doc.isRequired && !doc.uploaded)
            .map((doc) => doc.name)
            .toList() ??
        const <String>[];
    final requiredSummary = requiredNames.isNotEmpty
        ? ' (${requiredNames.join(', ')})'
        : '';

    return _verificationShell(
      background: AppColors.primaryLight.withValues(alpha: 0.35),
      borderColor: AppColors.primary.withValues(alpha: 0.3),
      icon: Icons.assignment_late_outlined,
      iconBackground: Colors.white.withValues(alpha: 0.65),
      iconForeground: AppColors.primaryDark,
      title: 'Dossier incomplet — Pièces requises',
      titleColor: AppColors.primaryDark,
      message:
          'Votre profil est créé ! Pour activer votre compte et recevoir des demandes de soins, veuillez importer vos pièces justificatives$requiredSummary.',
      messageColor: AppColors.textSecondary,
      action: ElevatedButton.icon(
        onPressed: () => _showDocumentsSheet(context, user),
        icon: const Icon(Icons.upload_file_rounded, size: 18),
        label: const Text('Fournir mes pièces'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          textStyle: AppTextStyles.labelSmall.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsCard(BuildContext context, AuthUser? user) {
    final bio = user?.bio?.trim();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Mes coordonnées',
                    style: AppTextStyles.h4.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => context.push(AppRoutes.editProfile),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF0B5F6E),
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Modifier'),
                ),
              ],
            ),
          ),
          _buildInfoRow(
            Icons.email_outlined,
            'Email',
            user?.email ?? '-',
            isFirst: true,
            showVerified: user?.emailVerified == true,
          ),
          _buildInfoRow(
            Icons.phone_outlined,
            'Téléphone',
            user?.phone != null
                ? '+212 ${user!.phone!.startsWith('0') ? user.phone!.substring(1) : user.phone}'
                : '-',
          ),
          _buildInfoRow(Icons.location_on_outlined, 'Ville', user?.city ?? '-'),
          _buildInfoRow(
            Icons.cake_outlined,
            'Naissance',
            user?.birthDate != null
                ? DateTimeUtils.formatDate(user!.birthDate!)
                : '-',
          ),
          if (bio != null && bio.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFEEF3F5))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F6F8),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.person_outline_rounded,
                          size: 17,
                          color: Color(0xFF5B7C84),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Biographie',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: const Color(0xFF6B8A93),
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Padding(
                    padding: const EdgeInsets.only(left: 48),
                    child: Text(
                      bio,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (user?.hasPendingChanges == true) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.warningContainer,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.hourglass_top_rounded,
                    size: 20,
                    color: AppColors.onWarningContainer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Des modifications de votre profil sont en attente de validation administrative.',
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
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value, {
    bool isFirst = false,
    bool showVerified = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: isFirst
            ? null
            : const Border(top: BorderSide(color: Color(0xFFEEF3F5))),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF2F6F8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 17, color: const Color(0xFF5B7C84)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: const Color(0xFF6B8A93),
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (showVerified) ...[
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 15,
                        color: AppColors.success,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionsSection(
    BuildContext context,
    AuthUser? user,
    AsyncValue<List<DocumentChecklistItem>> checklistAsync,
  ) {
    final requiredDocs =
        checklistAsync.valueOrNull?.where((doc) => doc.isRequired).toList() ??
        const [];
    final requiredCount = requiredDocs.length;
    final uploadedRequiredCount = requiredDocs
        .where((doc) => doc.uploaded)
        .length;
    final docsSubtitle = requiredCount > 0
        ? '$requiredCount pièce${requiredCount > 1 ? 's' : ''} requise${requiredCount > 1 ? 's' : ''}'
        : 'Pièces justificatives';
    final docsBadge = requiredCount > 0
        ? '$uploadedRequiredCount/$requiredCount'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Actions rapides',
          style: AppTextStyles.h4.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        _QuickActionRow(
          icon: Icons.description_outlined,
          iconBackground: const Color(0xFFFDF0E6),
          iconColor: const Color(0xFFB25E12),
          title: 'Documents',
          subtitle: docsSubtitle,
          badge: docsBadge,
          onTap: () => _showDocumentsSheet(context, user),
        ),
        const SizedBox(height: 10),
        _QuickActionRow(
          icon: Icons.edit_outlined,
          iconBackground: const Color(0xFFEFEAFB),
          iconColor: const Color(0xFF5B43B5),
          title: 'Profil public',
          subtitle: 'Photo, bio et spécialités',
          onTap: () => context.push(AppRoutes.editProfile),
        ),
        const SizedBox(height: 10),
        _QuickActionRow(
          icon: Icons.logout_rounded,
          iconBackground: AppColors.errorContainer,
          iconColor: AppColors.errorDark,
          title: 'Se déconnecter',
          subtitle: 'Quitter la session',
          onTap: () => _confirmLogout(context, ref),
        ),
      ],
    );
  }

  void _showDocumentsSheet(BuildContext context, AuthUser? user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const Icon(
                  Icons.folder_shared_outlined,
                  color: AppColors.primary,
                  size: 26,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Pièces justificatives requises',
                    style: AppTextStyles.h4,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Pour exercer sur Clinigoo et garantir la sécurité des patients, nous vérifions chaque professionnel de santé.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Consumer(
              builder: (context, ref, _) {
                final checklistAsync = ref.watch(
                  professionalDocumentChecklistProvider,
                );

                return checklistAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.errorContainer.withValues(alpha: 0.4),
                      borderRadius: AppRadius.sm,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.onErrorContainer,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Impossible de charger la liste des pièces requises.',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.onErrorContainer,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref.invalidate(
                            professionalDocumentChecklistProvider,
                          ),
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                  data: (docs) {
                    if (docs.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppRadius.sm,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          'Aucune pièce justificative configurée pour votre profession.',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: [
                        for (var i = 0; i < docs.length; i++) ...[
                          if (i > 0) const SizedBox(height: AppSpacing.sm),
                          _buildDocItem(
                            icon: docs[i].isValidated
                                ? Icons.verified_outlined
                                : (docs[i].isRejected
                                      ? Icons.error_outline_rounded
                                      : Icons.description_outlined),
                            title: docs[i].name,
                            subtitle:
                                docs[i].isRejected &&
                                    docs[i].rejectionReason != null &&
                                    docs[i].rejectionReason!.isNotEmpty
                                ? 'Rejeté : ${docs[i].rejectionReason}'
                                : docs[i].formatsSummary,
                            status: docs[i].statusLabel,
                            isDone: docs[i].isValidated,
                            isRejected: docs[i].isRejected,
                            isRequired: docs[i].isRequired,
                          ),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.primaryContainer.withValues(alpha: 0.3),
                borderRadius: AppRadius.sm,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Validation médicale effectuée sous 24h à 48h ouvrées après transmission des pièces.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (user?.isValidated != true && user?.isPending != true)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _openWebLogin(context);
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Importer mes pièces'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
                ),
              )
            else
              FilledButton.tonal(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryLight,
                  foregroundColor: AppColors.primaryDark,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
                ),
                child: const Text('Fermer'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openWebLogin(BuildContext context) async {
    final uri = AppConfig.webLoginUri;
    var launched = false;
    try {
      launched = widget.onLaunchWebLogin != null
          ? await widget.onLaunchWebLogin!(uri)
          : await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible d’ouvrir la page de connexion web ($uri).'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildDocItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required String status,
    required bool isDone,
    bool isRejected = false,
    bool isRequired = false,
  }) {
    final badgeBg = isDone
        ? AppColors.successContainer
        : isRejected
        ? AppColors.errorContainer
        : status == 'En examen'
        ? AppColors.warningContainer
        : isRequired
        ? AppColors.errorContainer.withValues(alpha: 0.6)
        : AppColors.border.withValues(alpha: 0.5);

    final badgeFg = isDone
        ? AppColors.onSuccessContainer
        : isRejected
        ? AppColors.onErrorContainer
        : status == 'En examen'
        ? AppColors.onWarningContainer
        : isRequired
        ? AppColors.onErrorContainer
        : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.sm,
        border: Border.all(
          color: isRejected
              ? AppColors.error.withValues(alpha: 0.5)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: isRejected ? AppColors.error : AppColors.primaryDark,
            size: 24,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: isRejected ? AppColors.error : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              status,
              style: AppTextStyles.labelSmall.copyWith(
                fontWeight: FontWeight.w700,
                color: badgeFg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).logout();
      if (context.mounted) {
        context.go(AppRoutes.login);
      }
    }
  }
}

class _QuickActionRow extends StatelessWidget {
  const _QuickActionRow({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE3ECF0)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: const Color(0xFF6B8A93),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      color: iconColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: Color(0xFF9AB0B7),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProFloatingBottomNav extends StatelessWidget {
  const _ProFloatingBottomNav({
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    const items = <(IconData, String)>[
      (Icons.home_outlined, 'Accueil'),
      (Icons.article_outlined, 'Demandes'),
      (Icons.event_note_outlined, 'Visites'),
      (Icons.person_outline_rounded, 'Profil'),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        (bottomInset > 0 ? bottomInset : 12) + 4,
      ),
      child: Container(
        height: 62,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140E2F3D),
              blurRadius: 26,
              offset: Offset(0, 10),
            ),
            BoxShadow(
              color: Color(0x080E2F3D),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Material(
          color: Colors.transparent,
          child: Row(
            children: List.generate(items.length, (index) {
              final (icon, label) = items[index];
              final selected = index == currentIndex;
              final color = selected
                  ? AppColors.primaryDark
                  : const Color(0xFF64748B);
              return Expanded(
                child: Tooltip(
                  message: label,
                  child: InkWell(
                    onTap: () => onSelect(index),
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 25, color: color),
                          const SizedBox(height: 5),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: selected ? 5.5 : 0,
                            height: selected ? 5.5 : 0,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryDark,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
