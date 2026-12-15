import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/clinigoo_ui_components.dart';
import '../domain/pro_care_request.dart';
import '../state/pro_care_request_providers.dart';

enum _ProRequestTab { nouvelles, offresEnvoyees, urgentes }

class ProCareRequestsScreen extends ConsumerStatefulWidget {
  const ProCareRequestsScreen({super.key});

  @override
  ConsumerState<ProCareRequestsScreen> createState() =>
      _ProCareRequestsScreenState();
}

class _ProCareRequestsScreenState extends ConsumerState<ProCareRequestsScreen> {
  _ProRequestTab _activeTab = _ProRequestTab.nouvelles;
  int? _selectedServiceId;
  String? _selectedDate; // YYYY-MM-DD

  ProCareRequestsFilter get _filter => (
        scope: 'available',
        serviceId: _selectedServiceId,
        date: _selectedDate,
      );

  bool get _hasActiveSheetFilters =>
      _selectedServiceId != null || _selectedDate != null;

  Future<void> _refresh() async {
    ref.invalidate(proCareRequestsProvider(_filter));
    await ref
        .read(proCareRequestsProvider(_filter).future)
        .then((_) {}, onError: (_) {});
  }

  Future<void> _openFilterSheet(List<ProServiceFilterItem> services) async {
    int? tempServiceId = _selectedServiceId;
    String? tempDate = _selectedDate;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xl,
              12,
              AppSpacing.xl,
              AppSpacing.lg + MediaQuery.paddingOf(ctx).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text('Filtrer les demandes', style: AppTextStyles.h3),
                    const Spacer(),
                    if (tempServiceId != null || tempDate != null)
                      TextButton(
                        onPressed: () => setSheetState(() {
                          tempServiceId = null;
                          tempDate = null;
                        }),
                        child: Text(
                          'Réinitialiser',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.coralDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Date filter
                Text(
                  'Date',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: tempDate != null
                          ? (DateTime.tryParse(tempDate!) ?? now)
                          : now,
                      firstDate: now.subtract(const Duration(days: 7)),
                      lastDate: now.add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      final y = picked.year.toString().padLeft(4, '0');
                      final m = picked.month.toString().padLeft(2, '0');
                      final d = picked.day.toString().padLeft(2, '0');
                      setSheetState(() => tempDate = '$y-$m-$d');
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryLight,
                    foregroundColor: AppColors.primaryDark,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.calendar_today_rounded, size: 17),
                  label: Text(
                    tempDate ?? 'Choisir une date',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),

                if (services.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Service',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _SheetFilterPill(
                        label: 'Tous',
                        selected: tempServiceId == null,
                        onTap: () => setSheetState(() => tempServiceId = null),
                      ),
                      for (final s in services)
                        _SheetFilterPill(
                          label: s.name,
                          selected: tempServiceId == s.id,
                          onTap: () =>
                              setSheetState(() => tempServiceId = s.id),
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _selectedServiceId = tempServiceId;
                      _selectedDate = tempDate;
                    });
                    Navigator.of(ctx).pop();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Appliquer les filtres',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(proCareRequestsProvider(_filter));
    final pageData = asyncData.value;
    final allItems = pageData?.items ?? const <ProCareRequest>[];
    final services = pageData?.services ?? const <ProServiceFilterItem>[];

    final nouvellesCount =
        allItems.where((r) => r.myLatestOffer?.isPending != true).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Header: Demandes + count subtitle + Filter squircle icon
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Demandes',
                      style: AppTextStyles.h1.copyWith(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      nouvellesCount == 0
                          ? 'Aucune nouvelle demande près de vous'
                          : '$nouvellesCount ${nouvellesCount > 1 ? 'nouvelles demandes' : 'nouvelle demande'} près de vous',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ClinigooIconButton(
                    icon: Icons.filter_list_rounded,
                    onPressed: () => _openFilterSheet(services),
                    tooltip: 'Filtrer',
                  ),
                  if (_hasActiveSheetFilters)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: AppColors.coral,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        // 2. Horizontal filter pills (shadowless)
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            children: [
              _TopFilterPill(
                label: 'Nouvelles',
                badgeCount: nouvellesCount > 0 ? nouvellesCount : null,
                selected: _activeTab == _ProRequestTab.nouvelles,
                onTap: () =>
                    setState(() => _activeTab = _ProRequestTab.nouvelles),
              ),
              const SizedBox(width: 10),
              _TopFilterPill(
                label: 'Offres envoyées',
                selected: _activeTab == _ProRequestTab.offresEnvoyees,
                onTap: () =>
                    setState(() => _activeTab = _ProRequestTab.offresEnvoyees),
              ),
              const SizedBox(width: 10),
              _TopFilterPill(
                label: 'Urgentes',
                selected: _activeTab == _ProRequestTab.urgentes,
                onTap: () =>
                    setState(() => _activeTab = _ProRequestTab.urgentes),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // 3. List of care request cards
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primaryDark,
            onRefresh: _refresh,
            child: asyncData.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primaryDark),
              ),
              error: (err, _) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.xl),
                children: [
                  const SizedBox(height: 60),
                  Center(
                    child: Text(
                      err.toString(),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: FilledButton.tonalIcon(
                      onPressed: _refresh,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryLight,
                        foregroundColor: AppColors.primaryDark,
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Réessayer'),
                    ),
                  ),
                ],
              ),
              data: (page) {
                final filtered = switch (_activeTab) {
                  _ProRequestTab.nouvelles => page.items,
                  _ProRequestTab.offresEnvoyees => page.items
                      .where((r) => r.myLatestOffer?.isPending == true)
                      .toList(),
                  _ProRequestTab.urgentes =>
                      page.items.where((r) => r.urgent).toList(),
                };

                if (filtered.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(32, 72, 32, 112),
                    children: [
                      Center(
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: const BoxDecoration(
                            color: Color(0xFFD9F1F6),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.inbox_outlined,
                            size: 36,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Aucune demande trouvée',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.h3.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Aucune demande ne correspond à vos critères pour le moment. Tirez vers le bas pour actualiser.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  );
                }

                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    4,
                    AppSpacing.lg,
                    112,
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    final req = filtered[index];
                    return _ProRequestCard(
                      request: req,
                      onOpenDetail: () async {
                        await context
                            .push(AppRoutes.careRequestDetailOf(req.id));
                        if (mounted) _refresh();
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

class _TopFilterPill extends StatelessWidget {
  const _TopFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryDark
              : Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(999),
          border: selected
              ? null
              : Border.all(color: const Color(0xFFDCEEF2), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                color: selected ? Colors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
            if (badgeCount != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.coral,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SheetFilterPill extends StatelessWidget {
  const _SheetFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryDark : AppColors.primaryLight,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: selected ? Colors.white : AppColors.primaryDark,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ProRequestCard extends StatelessWidget {
  const _ProRequestCard({
    required this.request,
    required this.onOpenDetail,
  });

  final ProCareRequest request;
  final VoidCallback onOpenDetail;

  String _relativeTime(DateTime? createdAt) {
    if (createdAt == null) return '';
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return "à l'instant";
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
    return 'il y a ${diff.inDays} j';
  }

  String _genderAge() {
    final g = (request.patientGender ?? '').trim().toLowerCase();
    final genderLabel = switch (g) {
      'male' || 'm' || 'homme' || 'masculin' => 'Homme',
      'female' || 'f' || 'femme' || 'féminin' || 'feminin' => 'Femme',
      _ => null,
    };
    final parts = <String>[
      ?genderLabel,
      if (request.patientAge != null) '${request.patientAge} ans',
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final hasPendingOffer = request.myLatestOffer?.isPending == true;
    final (Color dotColor, String statusLabel) = hasPendingOffer
        ? (const Color(0xFF059669), 'OFFRE ENVOYÉE')
        : request.urgent
            ? (AppColors.coralDark, 'URGENT')
            : (AppColors.primaryDark, 'NOUVELLE');

    final relTime = _relativeTime(request.createdAt);
    final refLine = [
      request.reference,
      if (relTime.isNotEmpty) relTime,
    ].join(' · ');
    final dateTimeLabel = [
      if (request.date != null && request.date!.trim().isNotEmpty)
        request.date!.trim()
      else if (request.urgent)
        "Aujourd'hui",
      if (request.time != null && request.time!.trim().isNotEmpty)
        request.time!.trim(),
    ].join(' ');
    final genderAge = _genderAge();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B0E2F3D),
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpenDetail,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Top status dot + reference & relative time
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        color: dotColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      refLine,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 2. Service Title + Price
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        request.serviceName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h4.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${request.displayPrice.round()} DH',
                      style: AppTextStyles.h4.copyWith(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 3. Inline meta row: clock + date/time, pin + city, gender/age
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (dateTimeLabel.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 14.5,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            dateTimeLabel,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    if (request.city != null &&
                        request.city!.trim().isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            request.city!.trim(),
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    if (genderAge.isNotEmpty)
                      Text(
                        genderAge,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // 4. Action buttons (borderless — no outline buttons)
                if (hasPendingOffer)
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            'En attente du patient',
                            style: TextStyle(
                              color: Color(0xFF047857),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.tonal(
                        onPressed: onOpenDetail,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryLight,
                          foregroundColor: AppColors.primaryDark,
                          minimumSize: const Size(110, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Détails',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  )
                else if (request.urgent)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onOpenDetail,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Faire une offre',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: onOpenDetail,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryLight,
                            foregroundColor: AppColors.primaryDark,
                            minimumSize: const Size(0, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Détails',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: onOpenDetail,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryDark,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Faire une offre',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
