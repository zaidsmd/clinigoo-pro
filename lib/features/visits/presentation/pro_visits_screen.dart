import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/errors/app_exception.dart';
import '../../care_requests/state/pro_care_request_providers.dart';
import '../domain/pro_visit.dart';
import '../state/pro_visit_providers.dart';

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
      await ref
          .read(proVisitRepositoryProvider)
          .updateVisitStatus(visit.id, newStatus);
      ref.invalidate(proVisitsProvider);
      ref.invalidate(proDashboardProvider);
      ref.invalidate(proCareRequestDetailProvider(visit.careRequestId));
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
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x080F172A),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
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
              const SizedBox(width: 8),
              Tooltip(
                message: 'Actualiser les visites',
                child: InkWell(
                  onTap: _isRefreshing ? null : _refresh,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: _isRefreshing
                        ? const Padding(
                            padding: EdgeInsets.all(9),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          )
                        : const Icon(
                            Icons.refresh_rounded,
                            size: 18,
                            color: AppColors.primaryDark,
                          ),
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
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: _isRefreshing ? null : _refresh,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Actualiser'),
                    ),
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
                      const SizedBox(height: AppSpacing.lg),
                      Center(
                        child: OutlinedButton.icon(
                          onPressed: _isRefreshing ? null : _refresh,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Actualiser'),
                        ),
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
                    AppSpacing.xl,
                  ),
                  itemCount: page.items.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final visit = page.items[index];
                    return _VisitCard(
                      visit: visit,
                      isUpdating: _updatingVisitId == visit.id,
                      onTap: () => context.push(
                        AppRoutes.careRequestDetailOf(visit.careRequestId),
                      ),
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
  });

  final ProVisit visit;
  final bool isUpdating;
  final VoidCallback onTap;
  final VoidCallback? onCall;
  final VoidCallback? onMaps;
  final VoidCallback? onStart;
  final VoidCallback? onComplete;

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

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x060F172A),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top badge + price
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 13, color: fg),
                        const SizedBox(width: 4),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            color: fg,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    visit.reference,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${visit.price.round()} MAD',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Text(
                visit.serviceName,
                style: AppTextStyles.h4.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),

              // Date & Time
              Row(
                children: [
                  const Icon(Icons.calendar_today_rounded,
                      size: 15, color: AppColors.primaryDark),
                  const SizedBox(width: 6),
                  Text(
                    visit.visitDate ?? 'Date à confirmer',
                    style: AppTextStyles.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (visit.visitTime != null &&
                      visit.visitTime!.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    const Icon(Icons.access_time_filled_rounded,
                        size: 15, color: AppColors.primaryDark),
                    const SizedBox(width: 5),
                    Text(
                      visit.visitTime!,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),

              // Patient + call
              Row(
                children: [
                  const Icon(Icons.person_outline_rounded,
                      size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      genderAge.isNotEmpty
                          ? '${visit.patientName} ($genderAge)'
                          : visit.patientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (onCall != null)
                    IconButton(
                      onPressed: onCall,
                      tooltip: 'Appeler',
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.successContainer,
                        foregroundColor: AppColors.onSuccessContainer,
                      ),
                      icon: const Icon(Icons.phone_rounded, size: 17),
                    ),
                ],
              ),

              if (fullAddress.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.place_outlined,
                        size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        fullAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                    if (onMaps != null)
                      TextButton.icon(
                        onPressed: onMaps,
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF047857),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.map_rounded, size: 15),
                        label: const Text(
                          'Maps',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              if (onStart != null || onComplete != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed:
                        isUpdating ? null : (onStart ?? onComplete),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: onStart != null
                          ? AppColors.primary
                          : AppColors.success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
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
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                    label: Text(
                      onStart != null
                          ? 'Démarrer la visite'
                          : 'Terminer la visite',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
