import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../../../core/errors/app_exception.dart';
import '../../care_requests/state/pro_care_request_providers.dart';
import '../domain/pro_visit.dart';
import '../state/pro_visit_providers.dart';
import 'widgets/pro_visit_review_sheet.dart';

class ProVisitsScreen extends ConsumerStatefulWidget {
  const ProVisitsScreen({super.key});

  @override
  ConsumerState<ProVisitsScreen> createState() => _ProVisitsScreenState();
}

class _ProVisitsScreenState extends ConsumerState<ProVisitsScreen> {
  String? _statusFilter; // null = all
  bool _isRefreshing = false;
  int? _updatingVisitId;

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      ref.invalidate(proVisitsProvider(_statusFilter));
      ref.invalidate(proDashboardProvider);
      await ref
          .read(proVisitsProvider(_statusFilter).future)
          .then((_) {}, onError: (_) {});
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _updateStatus(ProVisit visit, String newStatus) async {
    if (_updatingVisitId != null) return;
    setState(() => _updatingVisitId = visit.id);
    try {
      final updated = await ref
          .read(proVisitRepositoryProvider)
          .updateVisitStatus(visit.id, newStatus);
      ref.invalidate(proVisitsProvider);
      ref.invalidate(proDashboardProvider);
      ref.invalidate(proCareRequestDetailProvider(visit.careRequestId));
      if (newStatus == 'in_progress' || newStatus == 'completed') {
        await ref.read(authControllerProvider.notifier).refreshProfile();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newStatus == 'in_progress'
                ? 'Visite démarrée !'
                : 'Visite marquée comme terminée !',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      if (newStatus == 'in_progress') {
        context.go(AppRoutes.visitDetailOf(visit.id));
        return;
      }
      if (newStatus == 'completed') {
        final reviewed = await showProVisitReviewSheet(
          context,
          visit: updated,
        );
        if (reviewed && mounted) {
          ref.invalidate(proVisitsProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Merci pour votre évaluation !'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      }
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _updatingVisitId = null);
    }
  }

  Future<void> _callPhone(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    await launchUrl(uri);
  }

  Future<void> _openMaps(ProVisit visit) async {
    final fullAddress = [visit.addressLine, visit.city]
        .where((e) => e != null && e.trim().isNotEmpty)
        .join(', ');

    final Uri uri;
    if (visit.latitude != null && visit.longitude != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${visit.latitude},${visit.longitude}',
      );
    } else if (fullAddress.isNotEmpty) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(fullAddress)}',
      );
    } else {
      return;
    }

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final visitsAsync = ref.watch(proVisitsProvider(_statusFilter));
    final counts = visitsAsync.valueOrNull?.counts ?? const <String, int>{};

    return Column(
      children: [
        // Filter Header
        Container(
          decoration: const BoxDecoration(
            color: Colors.white
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterChip(
                        label: 'Toutes',
                        count: counts['all'],
                        selected: _statusFilter == null,
                        onTap: () => setState(() => _statusFilter = null),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Programmées',
                        count: counts['scheduled'],
                        selected: _statusFilter == 'scheduled',
                        onTap: () =>
                            setState(() => _statusFilter = 'scheduled'),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'En cours',
                        count: counts['in_progress'],
                        selected: _statusFilter == 'in_progress',
                        onTap: () =>
                            setState(() => _statusFilter = 'in_progress'),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Terminées',
                        count: counts['completed'],
                        selected: _statusFilter == 'completed',
                        onTap: () =>
                            setState(() => _statusFilter = 'completed'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Body
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refresh,
            child: visitsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              error: (err, _) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.xl),
                children: [
                  const SizedBox(height: 80),
                  Text(
                    err.toString(),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
              data: (page) {
                if (page.items.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    children: [
                      const SizedBox(height: 60),
                      Center(
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer
                                .withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.event_note_rounded,
                            size: 36,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Aucune visite programmée',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.h3
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Lorsqu’un patient acceptera votre proposition ou acceptation, votre visite apparaîtra ici.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  );
                }

                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    108,
                  ),
                  itemCount: page.items.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final visit = page.items[index];
                    return _VisitCard(
                      visit: visit,
                      isUpdating: _updatingVisitId == visit.id,
                      onTap: () async {
                        await context.push(
                          AppRoutes.visitDetailOf(visit.id),
                        );
                        if (mounted) _refresh();
                      },
                      onCall: visit.patientPhone != null &&
                              visit.patientPhone!.isNotEmpty
                          ? () => _callPhone(visit.patientPhone!)
                          : null,
                      onMaps: (visit.latitude != null &&
                                  visit.longitude != null) ||
                              (visit.addressLine != null &&
                                  visit.addressLine!.isNotEmpty) ||
                              (visit.city != null && visit.city!.isNotEmpty)
                          ? () => _openMaps(visit)
                          : null,
                      onStart: visit.isScheduled
                          ? () => _updateStatus(visit, 'in_progress')
                          : null,
                      onComplete: visit.isInProgress
                          ? () => _updateStatus(visit, 'completed')
                          : null,
                      onChat: () async {
                        await context.push(AppRoutes.visitChatOf(visit.id));
                        if (mounted) ref.invalidate(proVisitsProvider);
                      },
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              count != null ? '$label ($count)' : label,
              style: AppTextStyles.labelSmall.copyWith(
                color: selected ? Colors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.visit,
    required this.isUpdating,
    required this.onTap,
    this.onCall,
    this.onMaps,
    this.onStart,
    this.onComplete,
    required this.onChat,
  });

  final ProVisit visit;
  final bool isUpdating;
  final VoidCallback onTap;
  final VoidCallback? onCall;
  final VoidCallback? onMaps;
  final VoidCallback? onStart;
  final VoidCallback? onComplete;
  final VoidCallback onChat;

  String _formatGenderAge() {
    final g = (visit.patientGender ?? '').trim().toLowerCase();
    final genderLabel = switch (g) {
      'male' || 'm' || 'homme' || 'masculin' => 'Homme',
      'female' || 'f' || 'femme' || 'féminin' || 'feminin' => 'Femme',
      _ => null,
    };
    final parts = <String>[
      if (visit.patientAge != null) '${visit.patientAge} ans',
      ?genderLabel,
    ];
    return parts.join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, String statusLabel, IconData statusIcon) =
        switch (visit.status) {
      'in_progress' => (
          const Color(0xFFE0F2FE),
          const Color(0xFF0369A1),
          'En cours',
          Icons.play_circle_filled_rounded,
        ),
      'completed' => (
          AppColors.successContainer,
          AppColors.onSuccessContainer,
          'Terminée',
          Icons.check_circle_rounded,
        ),
      'cancelled' => (
          AppColors.errorContainer,
          AppColors.errorDark,
          'Annulée',
          Icons.cancel_rounded,
        ),
      _ => (
          const Color(0xFFEDE9FE),
          const Color(0xFF6D28D9),
          'Programmée',
          Icons.event_available_rounded,
        ),
    };

    final genderAge = _formatGenderAge();
    final fullAddress = [visit.addressLine, visit.city]
        .where((e) => e != null && e.trim().isNotEmpty)
        .join(', ');
    final initials = visit.patientName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final scheduleParts = <String>[
      visit.visitDate ?? 'Date à confirmer',
      if (visit.visitTime != null && visit.visitTime!.isNotEmpty)
        visit.visitTime!,
      if (visit.serviceDurationMinutes != null)
        '${visit.serviceDurationMinutes} min',
    ];
    final patientSubtitleParts = <String>[
      if (genderAge.isNotEmpty) genderAge,
      if (visit.city != null && visit.city!.trim().isNotEmpty)
        visit.city!.trim(),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B0E2F3D),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
          BoxShadow(
            color: Color(0x050E2F3D),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: _VisitCardBackdrop(
                    status: visit.status,
                    accent: fg,
                    softTint: bg,
                    watermarkIcon: statusIcon,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Quiet top meta row: dot status pill + unread dot + bold price
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: fg,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              color: fg,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (visit.unreadMessagesCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.coral,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.chat_bubble_rounded,
                              size: 10,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${visit.unreadMessagesCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Spacer(),
                    Text(
                      '${visit.price.round()} MAD',
                      style: AppTextStyles.h4.copyWith(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 2. Hero Service Title + crisp inline schedule
                Text(
                  visit.serviceName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.h3.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 14.5,
                      color: AppColors.primaryDark,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        scheduleParts.join('  ·  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 14),

                // 3. Compact Patient & Quick Utility Row (squircle avatar + call/maps)
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE3F7FA), Color(0xFFCCF0F7)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials.isNotEmpty ? initials : 'P',
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            visit.patientName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            patientSubtitleParts.isNotEmpty
                                ? patientSubtitleParts.join(' · ')
                                : (fullAddress.isNotEmpty
                                    ? fullAddress
                                    : visit.reference),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onCall != null) ...[
                      const SizedBox(width: 8),
                      _UtilityIconButton(
                        icon: Icons.phone_rounded,
                        backgroundColor: AppColors.successContainer,
                        foregroundColor: AppColors.onSuccessContainer,
                        tooltip: 'Appeler',
                        onTap: onCall!,
                      ),
                    ],
                    if (onMaps != null) ...[
                      const SizedBox(width: 8),
                      _UtilityIconButton(
                        icon: Icons.near_me_rounded,
                        backgroundColor: AppColors.primaryLight,
                        foregroundColor: AppColors.primaryDark,
                        tooltip: 'Itinéraire',
                        onTap: onMaps!,
                      ),
                    ],
                  ],
                ),

                // 4. Modern Bottom Action Bar (hidden once visit is completed/cancelled)
                if (!visit.isClosed) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: (onStart != null || onComplete != null) ? 2 : 1,
                        child: FilledButton.tonal(
                          onPressed: onChat,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryLight,
                            foregroundColor: AppColors.primaryDark,
                            minimumSize: const Size(0, 46),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 16.5,
                              ),
                              const SizedBox(width: 7),
                              const Flexible(
                                child: Text(
                                  'Message',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              if (visit.unreadMessagesCount > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.coral,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${visit.unreadMessagesCount}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (onStart != null || onComplete != null) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: FilledButton.icon(
                            onPressed:
                                isUpdating ? null : (onStart ?? onComplete),
                            style: FilledButton.styleFrom(
                              backgroundColor: onStart != null
                                  ? AppColors.primaryDark
                                  : AppColors.success,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 46),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: isUpdating
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    onStart != null
                                        ? Icons.play_arrow_rounded
                                        : Icons.check_rounded,
                                    size: 19,
                                  ),
                            label: Text(
                              onStart != null ? 'Démarrer' : 'Terminer',
                              style: const TextStyle(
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
              ],
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VisitCardBackdrop extends StatelessWidget {
  const _VisitCardBackdrop({
    required this.status,
    required this.accent,
    required this.softTint,
    required this.watermarkIcon,
  });

  final String status;
  final Color accent;
  final Color softTint;
  final IconData watermarkIcon;

  @override
  Widget build(BuildContext context) {
    final topRightGlow = switch (status) {
      'in_progress' => const Color(0xFF00B4D8),
      'completed' => const Color(0xFF10B981),
      'cancelled' => const Color(0xFFFF6B6B),
      _ => const Color(0xFF7C3AED),
    };

    return Stack(
      children: [
        // 1. Subtle status-tinted gradient wash
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                topRightGlow.withValues(alpha: 0.11),
                softTint.withValues(alpha: 0.18),
                Colors.white.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.36, 0.78],
            ),
          ),
        ),

        // 2. Soft decorative orb (top-right)
        Positioned(
          top: -36,
          right: -28,
          child: Container(
            width: 126,
            height: 126,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  topRightGlow.withValues(alpha: 0.14),
                  topRightGlow.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),

        // 3. Status-specific geometric ring / arc accent
        if (status == 'in_progress') ...[
          Positioned(
            top: -18,
            right: -18,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: topRightGlow.withValues(alpha: 0.16),
                  width: 1.5,
                ),
              ),
            ),
          ),
          Positioned(
            top: -34,
            right: -34,
            child: Container(
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: topRightGlow.withValues(alpha: 0.09),
                  width: 1.2,
                ),
              ),
            ),
          ),
        ] else if (status == 'completed') ...[
          Positioned(
            bottom: -28,
            left: -24,
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: topRightGlow.withValues(alpha: 0.06),
              ),
            ),
          ),
        ] else if (status == 'cancelled') ...[
          Positioned(
            top: 12,
            right: -12,
            child: Transform.rotate(
              angle: -0.35,
              child: Container(
                width: 96,
                height: 18,
                decoration: BoxDecoration(
                  color: topRightGlow.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ] else ...[
          // Scheduled: subtle Clinigoo-inspired open arc ring
          Positioned(
            top: -26,
            right: -20,
            child: Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: topRightGlow.withValues(alpha: 0.11),
                  width: 6,
                ),
              ),
            ),
          ),
        ],

        // 4. Delicate watermark icon in the top-right corner
        Positioned(
          top: 26,
          right: 12,
          child: Icon(
            watermarkIcon,
            size: 56,
            color: accent.withValues(alpha: 0.06),
          ),
        ),
      ],
    );
  }
}

class _UtilityIconButton extends StatelessWidget {
  const _UtilityIconButton({
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 18, color: foregroundColor),
          ),
        ),
      ),
    );
  }
}
