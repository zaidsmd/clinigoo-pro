import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/auth/models/auth_user.dart';
import '../../../core/utils/avatar_url.dart';
import '../../../core/widgets/clinigoo_ui_components.dart';
import '../../notifications/state/pro_notification_providers.dart';
import '../domain/pro_care_request.dart';
import '../state/pro_care_request_providers.dart';

/// Professional home dashboard matching the Clinigoo Pro brand design.
class ProHomeTab extends ConsumerWidget {
  const ProHomeTab({
    super.key,
    required this.user,
    required this.onOpenCareRequests,
  });

  final AuthUser user;
  final VoidCallback onOpenCareRequests;

  static const _weekdaysFr = <String>[
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];

  static const _shortMonthsFr = <String>[
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'P';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _todayLabel() {
    final now = DateTime.now();
    final day = _weekdaysFr[now.weekday - 1];
    final month = _shortMonthsFr[now.month - 1];
    return '$day ${now.day} $month';
  }

  String _formatAmount(double value) {
    final rounded = value.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      final posFromRight = rounded.length - i;
      if (i > 0 && posFromRight % 3 == 0) buf.write(' ');
      buf.write(rounded[i]);
    }
    return '${buf.toString()} DH';
  }

  Future<void> _openMaps(ProCareRequest req) async {
    Uri? uri;
    if (req.latitude != null && req.longitude != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${req.latitude},${req.longitude}',
      );
    } else {
      final query = [req.addressLine, req.city]
          .where((e) => e != null && e.trim().isNotEmpty)
          .join(', ');
      if (query.isNotEmpty) {
        uri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
        );
      }
    }
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashAsync = ref.watch(proDashboardProvider);
    final displayName = user.lastName.trim().isNotEmpty
        ? 'Dr ${user.lastName.trim()}'
        : (user.firstName.trim().isNotEmpty
            ? user.firstName.trim()
            : 'Professionnel');
    final avatarUrl = resolveAvatarUrl(user.avatarUrl);
    final subtitleParts = <String>[
      _todayLabel(),
      if (user.city != null && user.city!.trim().isNotEmpty) user.city!.trim(),
    ];

    return RefreshIndicator(
      color: AppColors.primaryDark,
      onRefresh: () async {
        ref.invalidate(proDashboardProvider);
        ref.invalidate(proNotificationsProvider);
        await ref
            .read(proDashboardProvider.future)
            .then((_) {}, onError: (_) {});
      },
      child: dashAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryDark),
        ),
        error: (err, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            const SizedBox(height: 60),
            Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A0E2F3D),
                    blurRadius: 20,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      color: AppColors.errorContainer,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.cloud_off_rounded,
                      color: AppColors.errorDark,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Impossible de charger le tableau de bord',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h4.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    err.toString(),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => ref.invalidate(proDashboardProvider),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          ],
        ),
        data: (data) {
          final nextVisit = data.upcomingCareRequests.isNotEmpty
              ? data.upcomingCareRequests.first
              : null;

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              112,
            ),
            children: [
              // 1. Header: Squircle avatar + Greeting/Date/City + Disponible pill
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primaryDark,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.center,
                    child: avatarUrl != null
                        ? Image.network(
                            avatarUrl,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Text(
                              _initials(user.fullName),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        : Text(
                            _initials(user.fullName),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bonjour $displayName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.h3.copyWith(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitleParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Consumer(
                    builder: (context, ref, _) {
                      final unread = ref
                              .watch(proNotificationsProvider)
                              .valueOrNull
                              ?.unreadCount ??
                          0;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClinigooIconButton(
                            icon: Icons.notifications_none_rounded,
                            onPressed: () async {
                              await context.push(AppRoutes.notifications);
                              ref.invalidate(proNotificationsProvider);
                            },
                            tooltip: 'Notifications',
                          ),
                          if (unread > 0)
                            Positioned(
                              top: -3,
                              right: -3,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 18,
                                  minHeight: 18,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.coral,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    unread > 99 ? '99+' : '$unread',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0D0E2F3D),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Disponible',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 2. 3-Column KPI Stat Cards
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: "Visites\naujourd'hui",
                      value: '${data.visitsToday}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      label: 'Offres\nenvoyées',
                      value: '${data.offersSent}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      label: 'Note moyenne',
                      value: data.averageRating != null
                          ? data.averageRating!.toStringAsFixed(1).replaceAll('.', ',')
                          : '—',
                      showStar: true,
                    ),
                  ),
                ],
              ),

              // 3. Prochaine visite Hero Card (only when there is an upcoming visit)
              if (nextVisit != null) ...[
                const SizedBox(height: 18),
                _NextVisitHeroCard(
                  request: nextVisit,
                  onDirections: () => _openMaps(nextVisit),
                  onOpenVisit: () {
                    if (nextVisit.visitId != null) {
                      context.push(AppRoutes.visitDetailOf(nextVisit.visitId!));
                    } else {
                      context.push(AppRoutes.careRequestDetailOf(nextVisit.id));
                    }
                  },
                ),
              ],
              const SizedBox(height: 22),

              // 4. Nouvelles demandes section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Nouvelles demandes',
                    style: AppTextStyles.h3.copyWith(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  GestureDetector(
                    onTap: onOpenCareRequests,
                    child: Text(
                      'Tout voir',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (data.recentCareRequests.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 26,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A0E2F3D),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.inbox_outlined,
                          size: 26,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Aucune nouvelle demande',
                        style: AppTextStyles.h4.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Les nouvelles demandes correspondant à vos soins apparaîtront ici.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...data.recentCareRequests.take(3).map(
                      (req) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _NewRequestCard(
                          request: req,
                          onView: () =>
                              context.push(AppRoutes.careRequestDetailOf(req.id)),
                          onOffer: () =>
                              context.push(AppRoutes.careRequestDetailOf(req.id)),
                        ),
                      ),
                    ),

              const SizedBox(height: 8),

              // 5. Cette semaine — 7-day revenue bar chart card
              _WeeklyRevenueCard(
                totalLabel: _formatAmount(data.weeklyRevenue),
                bars: data.weeklyBars,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    this.showStar = false,
  });

  final String label;
  final String value;
  final bool showStar;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 102,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0E2F3D),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                value,
                style: AppTextStyles.h2.copyWith(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  height: 1.0,
                ),
              ),
              if (showStar) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.star_rounded,
                  size: 19,
                  color: AppColors.textPrimary,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _NextVisitHeroCard extends StatelessWidget {
  const _NextVisitHeroCard({
    required this.request,
    required this.onDirections,
    required this.onOpenVisit,
  });

  final ProCareRequest request;
  final VoidCallback onDirections;
  final VoidCallback onOpenVisit;

  @override
  Widget build(BuildContext context) {
    final timePrefix = (request.time != null && request.time!.trim().isNotEmpty)
        ? '${request.time!.trim()} · '
        : '';
    final locationParts = <String>[
      request.patientName,
      if (request.addressLine != null && request.addressLine!.trim().isNotEmpty)
        request.addressLine!.trim(),
      if (request.city != null && request.city!.trim().isNotEmpty)
        request.city!.trim(),
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A7D99), Color(0xFF086B84)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A7D99).withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -34,
            child: IgnorePointer(
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 22,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: Prochaine visite pill + date/status
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Prochaine visite',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (request.date != null && request.date!.trim().isNotEmpty)
                      Text(
                        request.date!.trim(),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Hero title: time · service
                Text(
                  '$timePrefix${request.serviceName}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.h3.copyWith(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 5),

                // Patient + Address subtitle
                Text(
                  locationParts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 18),

                // Two borderless action buttons
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: onDirections,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Itinéraire',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: onOpenVisit,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primaryDark,
                          minimumSize: const Size(0, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Voir la visite',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NewRequestCard extends StatelessWidget {
  const _NewRequestCard({
    required this.request,
    required this.onView,
    required this.onOffer,
  });

  final ProCareRequest request;
  final VoidCallback onView;
  final VoidCallback onOffer;

  @override
  Widget build(BuildContext context) {
    final metaParts = <String>[
      if (request.date != null && request.date!.trim().isNotEmpty)
        request.date!.trim(),
      if (request.time != null && request.time!.trim().isNotEmpty)
        request.time!.trim(),
      if (request.city != null && request.city!.trim().isNotEmpty)
        request.city!.trim(),
    ];
    final desc = (request.description != null &&
            request.description!.trim().isNotEmpty)
        ? request.description!.trim()
        : (request.notes != null && request.notes!.trim().isNotEmpty)
            ? request.notes!.trim()
            : null;
    final hasPendingOffer = request.myLatestOffer?.isPending == true;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B0E2F3D),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title + Urgent/Price badge
          Row(
            children: [
              Expanded(
                child: Text(
                  request.serviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.h4.copyWith(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (request.urgent)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEECEE),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Urgent',
                    style: TextStyle(
                      color: AppColors.coralDark,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${request.displayPrice.round()} DH',
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          if (metaParts.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              metaParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
          if (desc != null) ...[
            const SizedBox(height: 8),
            Text(
              desc,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textPrimary.withValues(alpha: 0.85),
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 14),

          // Action row (borderless tonal + primary)
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: onView,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryLight,
                    foregroundColor: AppColors.primaryDark,
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Voir',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
              if (!hasPendingOffer) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: onOffer,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Faire une offre',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _WeeklyRevenueCard extends StatelessWidget {
  const _WeeklyRevenueCard({
    required this.totalLabel,
    required this.bars,
  });

  final String totalLabel;
  final List<double> bars;

  static const _dayLabels = <String>[
    'Lun',
    'Mar',
    'Mer',
    'Jeu',
    'Ven',
    'Sam',
    'Dim',
  ];

  @override
  Widget build(BuildContext context) {
    final maxVal = bars.fold<double>(0, math.max);
    final todayIdx = DateTime.now().weekday - 1; // 0=Mon..6=Sun

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0E2F3D),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Cette semaine',
                style: AppTextStyles.h4.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                totalLabel,
                style: AppTextStyles.h4.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 78,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (i) {
                final amount = i < bars.length ? bars[i] : 0.0;
                final ratio = maxVal > 0 ? (amount / maxVal) : 0.0;
                final barHeight = amount > 0
                    ? (16.0 + ratio * 38.0).clamp(16.0, 54.0)
                    : 5.0;
                final isHighlighted =
                    amount > 0 && (i == todayIdx || ratio >= 0.65);

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        width: 28,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: amount == 0
                              ? const Color(0xFFE3F5F9)
                              : isHighlighted
                                  ? AppColors.primary
                                  : const Color(0xFFD2EEF4),
                          borderRadius: BorderRadius.circular(
                            amount == 0 ? 999 : 8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _dayLabels[i],
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
