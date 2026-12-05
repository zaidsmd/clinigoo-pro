import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../domain/pro_care_request.dart';
import '../state/pro_care_request_providers.dart';

class ProCareRequestsScreen extends ConsumerStatefulWidget {
  const ProCareRequestsScreen({super.key});

  @override
  ConsumerState<ProCareRequestsScreen> createState() =>
      _ProCareRequestsScreenState();
}

class _ProCareRequestsScreenState extends ConsumerState<ProCareRequestsScreen> {
  String _scope = 'available'; // available | assigned
  int? _selectedServiceId;
  String? _selectedDate;
  bool _isRefreshing = false;

  ProCareRequestsFilter get _filter => (
        scope: _scope,
        serviceId: _selectedServiceId,
        date: _selectedDate,
      );

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      ref.invalidate(proCareRequestsProvider(_filter));
      ref.invalidate(proDashboardProvider);
      await ref
          .read(proCareRequestsProvider(_filter).future)
          .then((_) {}, onError: (_) {});
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _selectedDate != null
        ? (DateTime.tryParse(_selectedDate!) ?? now)
        : now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      final y = picked.year.toString().padLeft(4, '0');
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      setState(() => _selectedDate = '$y-$m-$d');
    }
  }

  @override
  Widget build(BuildContext context) {
    final requestsAsync = ref.watch(proCareRequestsProvider(_filter));

    return Column(
      children: [
        // Elevated Filter Header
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Scope toggle
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    _ScopeTab(
                      label: 'Disponibles',
                      icon: Icons.explore_outlined,
                      selected: _scope == 'available',
                      onTap: () => setState(() => _scope = 'available'),
                    ),
                    _ScopeTab(
                      label: 'Mes interventions',
                      icon: Icons.event_available_outlined,
                      selected: _scope == 'assigned',
                      onTap: () => setState(() => _scope = 'assigned'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Date filter + Service chips row
              Row(
                children: [
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _selectedDate != null
                            ? AppColors.primary
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _selectedDate != null
                              ? AppColors.primary
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_month_rounded,
                            size: 16,
                            color: _selectedDate != null
                                ? Colors.white
                                : AppColors.primaryDark,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _selectedDate ?? 'Date',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: _selectedDate != null
                                  ? Colors.white
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_selectedDate != null) ...[
                            const SizedBox(width: 5),
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _selectedDate = null),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: requestsAsync.maybeWhen(
                        data: (page) => _ServiceChipsRow(
                          services: page.services,
                          selectedId: _selectedServiceId,
                          onSelect: (id) =>
                              setState(() => _selectedServiceId = id),
                        ),
                        orElse: () => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Actualiser les demandes',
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
            ],
          ),
        ),

        // List Body
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refresh,
            child: requestsAsync.when(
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
                            Icons.medical_information_rounded,
                            size: 36,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        _scope == 'available'
                            ? 'Aucune demande disponible'
                            : 'Aucune intervention assignée',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.h3
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _scope == 'available'
                            ? 'Les nouvelles demandes correspondant à vos prestations apparaîtront ici.'
                            : 'Acceptez une demande ou envoyez une offre pour planifier vos interventions.',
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
                    AppSpacing.xxl,
                  ),
                  itemCount: page.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final req = page.items[index];
                    return _CareRequestCard(
                      request: req,
                      onTap: () async {
                        await context
                            .push(AppRoutes.careRequestDetailOf(req.id));
                        ref.invalidate(proCareRequestsProvider(_filter));
                        ref.invalidate(proDashboardProvider);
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

class _ScopeTab extends StatelessWidget {
  const _ScopeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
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
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color:
                    selected ? AppColors.primaryDark : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTextStyles.labelMedium.copyWith(
                  color: selected
                      ? AppColors.primaryDark
                      : AppColors.textSecondary,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceChipsRow extends StatelessWidget {
  const _ServiceChipsRow({
    required this.services,
    required this.selectedId,
    required this.onSelect,
  });

  final List<ProServiceFilterItem> services;
  final int? selectedId;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView(
      scrollDirection: Axis.horizontal,
      children: [
        _FilterChip(
          label: 'Tous services',
          selected: selectedId == null,
          onTap: () => onSelect(null),
        ),
        for (final s in services) ...[
          const SizedBox(width: 6),
          _FilterChip(
            label: s.name,
            selected: selectedId == s.id,
            onTap: () => onSelect(selectedId == s.id ? null : s.id),
          ),
        ],
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(
            color: selected ? Colors.white : AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _CareRequestCard extends StatelessWidget {
  const _CareRequestCard({required this.request, required this.onTap});

  final ProCareRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final offer = request.myLatestOffer;
    final accentColor = request.isAssignedToMe
        ? AppColors.success
        : request.urgent
            ? const Color(0xFFF59E0B)
            : AppColors.primary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: request.urgent
                ? const Color(0xFFFCD34D)
                : const Color(0xFFE5E7EB),
            width: request.urgent ? 1.4 : 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4.5, color: accentColor),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header row: icon + title + price pill
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                request.isAssignedToMe
                                    ? Icons.event_available_rounded
                                    : request.urgent
                                        ? Icons.bolt_rounded
                                        : Icons.medical_services_rounded,
                                color: accentColor,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    request.serviceName,
                                    style: AppTextStyles.h4.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    request.reference,
                                    style: AppTextStyles.labelSmall.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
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
                                color: const Color(0xFFF0FDFA),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF99F6E4),
                                ),
                              ),
                              child: Text(
                                '${request.displayPrice.round()} MAD',
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: const Color(0xFF0F766E),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Patient + City + Date chips
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _MetaPill(
                              icon: Icons.person_outline_rounded,
                              text: request.patientName,
                            ),
                            if (request.city != null &&
                                request.city!.isNotEmpty)
                              _MetaPill(
                                icon: Icons.location_on_outlined,
                                text: request.city!,
                              ),
                            _MetaPill(
                              icon: Icons.calendar_today_rounded,
                              text:
                                  '${request.date ?? "Date flexible"}${request.time != null ? " • ${request.time}" : ""}',
                              highlight: true,
                            ),
                          ],
                        ),

                        if (request.description != null &&
                            request.description!.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            request.description!.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                              height: 1.35,
                            ),
                          ),
                        ],

                        const SizedBox(height: 12),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        const SizedBox(height: 10),

                        // Footer: status pill + CTA
                        Row(
                          children: [
                            if (request.isAssignedToMe)
                              _StatusPill(
                                text: 'Programmée',
                                bg: AppColors.successContainer,
                                fg: AppColors.success,
                              )
                            else if (offer != null && offer.isPending)
                              _StatusPill(
                                text:
                                    'Offre envoyée (${offer.proposedPrice.round()} MAD)',
                                bg: const Color(0xFFE0F2FE),
                                fg: const Color(0xFF0369A1),
                              )
                            else if (offer != null && offer.isRefused)
                              const _StatusPill(
                                text: 'Offre refusée • Re-proposer',
                                bg: Color(0xFFFEE2E2),
                                fg: Color(0xFFB91C1C),
                              )
                            else if (request.urgent)
                              const _StatusPill(
                                text: 'Demande urgente',
                                bg: Color(0xFFFEF3C7),
                                fg: Color(0xFFB45309),
                              )
                            else
                              const _StatusPill(
                                text: 'Disponible',
                                bg: Color(0xFFF1F5F9),
                                fg: Color(0xFF475569),
                              ),
                            const Spacer(),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Détails',
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: AppColors.primaryDark,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.text,
    this.highlight = false,
  });

  final IconData icon;
  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.primaryContainer.withValues(alpha: 0.45)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: highlight ? AppColors.primaryDark : AppColors.textSecondary,
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: AppTextStyles.labelSmall.copyWith(
              color: highlight ? AppColors.primaryDark : AppColors.textPrimary,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text, required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
