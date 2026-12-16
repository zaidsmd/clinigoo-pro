import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/config/app_config.dart';
import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/clinigoo_ui_components.dart';
import '../../care_requests/state/pro_care_request_providers.dart';
import '../domain/pro_visit.dart';
import '../state/pro_visit_providers.dart';
import 'widgets/pro_visit_review_sheet.dart';

class ProVisitDetailScreen extends ConsumerStatefulWidget {
  const ProVisitDetailScreen({super.key, required this.visitId});

  final int visitId;

  @override
  ConsumerState<ProVisitDetailScreen> createState() =>
      _ProVisitDetailScreenState();
}

class _ProVisitDetailScreenState extends ConsumerState<ProVisitDetailScreen> {
  bool _updatingStatus = false;

  // ── Data / navigation ────────────────────────────────────────────────

  Future<void> _refresh() async {
    ref.invalidate(proVisitDetailProvider(widget.visitId));
    await ref
        .read(proVisitDetailProvider(widget.visitId).future)
        .then((_) {}, onError: (_) {});
  }

  Future<void> _openChat(ProVisit visit) async {
    await context.push(AppRoutes.visitChatOf(visit.id));
    if (!mounted) return;
    ref.invalidate(proVisitDetailProvider(widget.visitId));
    ref.invalidate(proVisitsProvider);
    ref.invalidate(proDashboardProvider);
    ref.invalidate(proCareRequestsProvider);
  }

  // ── Feedback helpers ─────────────────────────────────────────────────

  void _showSnack(String message, {bool success = true}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(AppSpacing.md),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
        backgroundColor: success ? AppColors.success : AppColors.errorDark,
        duration: const Duration(milliseconds: 3200),
        content: Row(
          children: [
            Icon(
              success ? Icons.check_circle_rounded : Icons.error_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copyText(String text, String successMessage) async {
    await Clipboard.setData(ClipboardData(text: text));
    _showSnack(successMessage);
  }

  // ── Status update ────────────────────────────────────────────────────

  Future<void> _updateStatus(ProVisit visit, String newStatus) async {
    if (_updatingStatus) return;

    final confirmed = await _showStatusConfirmation(visit, newStatus);
    if (confirmed != true || !mounted) return;

    HapticFeedback.mediumImpact();
    setState(() => _updatingStatus = true);
    try {
      final updated = await ref
          .read(proVisitRepositoryProvider)
          .updateVisitStatus(visit.id, newStatus);
      ref.invalidate(proVisitDetailProvider(widget.visitId));
      ref.invalidate(proVisitsProvider);
      ref.invalidate(proDashboardProvider);
      ref.invalidate(proCareRequestsProvider);
      if (newStatus == 'in_progress' || newStatus == 'completed') {
        await ref.read(authControllerProvider.notifier).refreshProfile();
      }
      if (!mounted) return;
      _showSnack(switch (newStatus) {
        'in_progress' => 'Visite démarrée — bon soin !',
        'completed' => 'Visite terminée. Merci !',
        'cancelled' => 'Visite annulée.',
        _ => 'Statut de la visite mis à jour.',
      });
      if (newStatus == 'completed') {
        final reviewed = await showProVisitReviewSheet(
          context,
          visit: updated,
        );
        if (reviewed && mounted) {
          ref.invalidate(proVisitDetailProvider(widget.visitId));
          ref.invalidate(proVisitsProvider);
          _showSnack('Merci pour votre évaluation !');
        }
      }
    } on AppException catch (e) {
      _showSnack(e.message, success: false);
    } catch (_) {
      _showSnack(
        'Une erreur est survenue. Veuillez réessayer.',
        success: false,
      );
    } finally {
      if (mounted) setState(() => _updatingStatus = false);
    }
  }

  /// Modern bottom-sheet confirmation (replaces the plain [AlertDialog]).
  Future<bool?> _showStatusConfirmation(
    ProVisit visit,
    String newStatus,
  ) async {
    final (title, body, confirmLabel, confirmColor, icon) = switch (newStatus) {
      'in_progress' => (
        'Démarrer la visite ?',
        'Le statut passera à « En cours » pour ${visit.patientName}. '
            'Le patient pourra vous contacter pendant l’intervention.',
        'Démarrer la visite',
        AppColors.primaryDark,
        Icons.play_circle_filled_rounded,
      ),
      'completed' => (
        'Terminer la visite ?',
        'Confirmez que le soin a bien été réalisé pour '
            '${visit.patientName}. La discussion sera clôturée.',
        'Terminer la visite',
        AppColors.success,
        Icons.task_alt_rounded,
      ),
      'cancelled' => (
        'Annuler cette visite ?',
        'Cette action est irréversible. Le patient sera informé de '
            'l’annulation de la visite.',
        'Annuler la visite',
        AppColors.coralDark,
        Icons.cancel_rounded,
      ),
      _ => (
        'Mettre à jour ?',
        'Confirmer le changement de statut ?',
        'Confirmer',
        AppColors.primaryDark,
        Icons.info_rounded,
      ),
    };

    final dateTime =
        '${_dateLabel(visit)}${_timeLabel(visit) != null ? ' · ${_timeLabel(visit)}' : ''}';

    return showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: confirmColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: confirmColor),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(title, textAlign: TextAlign.center, style: AppTextStyles.h3),
            const SizedBox(height: AppSpacing.xs),
            Text(
              body,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(height: 1.5),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: AppRadius.sm,
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_available_rounded,
                    size: 18,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          visit.serviceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelMedium.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${visit.patientName} • $dateTime',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: confirmColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
                ),
                child: Text(
                  confirmLabel,
                  style: AppTextStyles.buttonMedium.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
                ),
                child: Text(
                  'Retour',
                  style: AppTextStyles.buttonMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── External actions ─────────────────────────────────────────────────

  Future<void> _callPhone(String phone) async {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return;
    final ok = await launchUrl(Uri(scheme: 'tel', path: trimmed));
    if (!ok) _showSnack('Impossible de lancer l’appel.', success: false);
  }

  Future<void> _openDocument(ProVisitDocument doc) async {
    final resolved = _resolveDocUrl(doc.url);
    if (doc.isImage) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: const Color(0xFF0B141A),
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.originalName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            [
                              'Image',
                              if (doc.formattedSize.isNotEmpty)
                                doc.formattedSize,
                            ].join(' • '),
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        final uri = Uri.tryParse(resolved);
                        if (uri != null) {
                          launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      tooltip: 'Ouvrir dans le navigateur',
                      icon: const Icon(
                        Icons.open_in_new_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      tooltip: 'Fermer',
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4,
                  child: Image.network(
                    resolved,
                    width: double.infinity,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.4,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (_, _, _) => const Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white54,
                            size: 40,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Aperçu indisponible',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.zoom_in_rounded,
                      size: 14,
                      color: Colors.white38,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Pincez pour zoomer',
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      return;
    }

    final uri = Uri.tryParse(resolved);
    if (uri == null) {
      _showSnack('Document indisponible.', success: false);
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) _showSnack('Impossible d’ouvrir ce document.', success: false);
  }

  String _resolveDocUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final base = AppConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    if (trimmed.startsWith('/')) return '$base$trimmed';
    return '$base/$trimmed';
  }

  Future<void> _openMaps(ProVisit visit) async {
    final String? query;
    if (visit.latitude != null && visit.longitude != null) {
      query = '${visit.latitude},${visit.longitude}';
    } else {
      final address = _fullAddress(visit);
      query = address.isEmpty ? null : address;
    }
    if (query == null) return;
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      _showSnack('Impossible d’ouvrir Google Maps.', success: false);
    }
  }

  // ── Formatting helpers ───────────────────────────────────────────────

  String _fullAddress(ProVisit visit) => [
    visit.addressLine,
    visit.city,
  ].where((e) => e != null && e.trim().isNotEmpty).join(', ');

  String _badgeLabel(int count) => count > 99 ? '99+' : '$count';

  String _formatPrice(double price) {
    final rounded = price.round();
    final negative = rounded < 0;
    var digits = rounded.abs().toString();
    final groups = <String>[];
    while (digits.length > 3) {
      groups.insert(0, digits.substring(digits.length - 3));
      digits = digits.substring(0, digits.length - 3);
    }
    groups.insert(0, digits);
    return '${negative ? '-' : ''}${groups.join(' ')} MAD';
  }

  String _pad2(int value) => value.toString().padLeft(2, '0');

  String _formatDate(DateTime d) =>
      '${_pad2(d.day)}/${_pad2(d.month)}/${d.year}';

  String _formatTime(DateTime d) => '${_pad2(d.hour)}h${_pad2(d.minute)}';

  String _shortDateTime(DateTime? d) =>
      d == null ? '' : '${_formatDate(d)} · ${_formatTime(d)}';

  String _dateLabel(ProVisit visit) {
    if (visit.visitDate != null && visit.visitDate!.trim().isNotEmpty) {
      return visit.visitDate!.trim();
    }
    if (visit.scheduledAt != null) return _formatDate(visit.scheduledAt!);
    return 'Date à confirmer';
  }

  String? _timeLabel(ProVisit visit) {
    if (visit.visitTime != null && visit.visitTime!.trim().isNotEmpty) {
      return visit.visitTime!.trim();
    }
    if (visit.scheduledAt != null) return _formatTime(visit.scheduledAt!);
    return null;
  }

  String? _durationLabel(ProVisit visit) {
    final minutes = visit.serviceDurationMinutes;
    if (minutes != null && minutes > 0) return '$minutes min';
    final hours = visit.durationHours;
    if (hours != null && hours > 0) {
      final totalMinutes = (hours * 60).round();
      if (totalMinutes >= 60) {
        final h = totalMinutes ~/ 60;
        final m = totalMinutes % 60;
        return m == 0 ? '$h h' : '$h h ${_pad2(m)}';
      }
      return '$totalMinutes min';
    }
    return null;
  }

  String? _formatGenderAge(ProVisit visit) {
    final parts = <String>[];
    final g = visit.patientGender?.toLowerCase().trim();
    if (g == 'm' || g == 'male' || g == 'homme' || g == 'masculin') {
      parts.add('Homme');
    } else if (g == 'f' ||
        g == 'female' ||
        g == 'femme' ||
        g == 'féminin' ||
        g == 'feminin') {
      parts.add('Femme');
    } else if (visit.patientGender != null &&
        visit.patientGender!.trim().isNotEmpty) {
      parts.add(visit.patientGender!.trim());
    }
    if (visit.patientAge != null && visit.patientAge! > 0) {
      parts.add('${visit.patientAge} ans');
    }
    return parts.isEmpty ? null : parts.join(' • ');
  }

  (List<Color>, String, IconData) _statusStyle(String status) {
    return switch (status) {
      'in_progress' => (
        const [AppColors.primaryDark, AppColors.primary],
        'En cours',
        Icons.play_circle_filled_rounded,
      ),
      'completed' => (
        const [Color(0xFF047857), AppColors.success],
        'Terminée',
        Icons.check_circle_rounded,
      ),
      'cancelled' => (
        const [Color(0xFFB91C1C), AppColors.coralDark],
        'Annulée',
        Icons.cancel_rounded,
      ),
      _ => (
        const [AppColors.primaryDark, AppColors.primaryMid],
        'Programmée',
        Icons.event_available_rounded,
      ),
    };
  }

  // ── Build ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final visitAsync = ref.watch(proVisitDetailProvider(widget.visitId));
    final currentVisit = visitAsync.value;
    final isLocked = currentVisit?.isInProgress ?? false;

    return PopScope(
      canPop: !isLocked,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _buildAppBar(currentVisit),
        body: SafeArea(
          top: false,
          child: visitAsync.when(
            loading: () => const _SkeletonScreen(),
            error: (_, _) => _ErrorState(onRetry: _refresh),
            data: (visit) => _buildData(visit),
          ),
        ),
      ),
    );
  }

  AppBar _buildAppBar(ProVisit? visit) {
    final address = visit == null ? '' : _fullAddress(visit);
    final isLocked = visit?.isInProgress ?? false;
    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      automaticallyImplyLeading: false,
      leading: isLocked
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Center(
                child: ClinigooIconButton(
                  icon: Icons.arrow_back_rounded,
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go(AppRoutes.dashboard);
                    }
                  },
                  tooltip: 'Retour',
                ),
              ),
            ),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Détails de la visite',
            style: AppTextStyles.h3.copyWith(fontSize: 18),
          ),
          if (visit != null)
            Text(
              '${visit.reference} • ${visit.patientName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      actions: [
        if (visit != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: PopupMenuButton<String>(
                tooltip: 'Plus d’actions',
                color: AppColors.surface,
                shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
                onSelected: (value) {
                  switch (value) {
                    case 'copy_ref':
                      _copyText(
                        visit.reference,
                        'Référence copiée dans le presse-papiers',
                      );
                    case 'copy_addr':
                      _copyText(
                        address,
                        'Adresse copiée dans le presse-papiers',
                      );
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'copy_ref',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.content_copy_rounded,
                          size: 18,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Copier la référence',
                          style: AppTextStyles.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  if (address.isNotEmpty)
                    PopupMenuItem(
                      value: 'copy_addr',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: AppColors.primaryDark,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Copier l’adresse',
                            style: AppTextStyles.labelMedium,
                          ),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.border.withValues(alpha: 0.8),
                    ),
                    boxShadow: AppShadows.soft,
                  ),
                  child: const Icon(
                    Icons.more_horiz_rounded,
                    size: 22,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildData(ProVisit visit) {
    final (gradientColors, statusLabel, statusIcon) = _statusStyle(
      visit.status,
    );
    final genderAge = _formatGenderAge(visit);
    final fullAddress = _fullAddress(visit);
    final hasMaps =
        (visit.latitude != null && visit.longitude != null) ||
        fullAddress.isNotEmpty;
    final hasPhone =
        visit.patientPhone != null && visit.patientPhone!.trim().isNotEmpty;
    final dateLabel = _dateLabel(visit);
    final timeLabel = _timeLabel(visit);
    final durationLabel = _durationLabel(visit);

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primaryDark,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: visit.isInProgress
                        ? Padding(
                            key: const ValueKey('in_progress_lock_banner'),
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: AppRadius.md,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.lock_clock_rounded,
                                    size: 20,
                                    color: AppColors.primaryDark,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Visite en cours — terminez cette visite pour accéder au reste de l’application.',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.w700,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
                // 1 ── Hero
                _EntranceItem(
                  index: 0,
                  child: _buildHero(
                    visit: visit,
                    gradientColors: gradientColors,
                    statusLabel: statusLabel,
                    statusIcon: statusIcon,
                    dateLabel: dateLabel,
                    timeLabel: timeLabel,
                    durationLabel: durationLabel,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 2 ── Quick actions (Appeler / Itinéraire / Discussion)
                _EntranceItem(
                  index: 1,
                  child: Row(
                    children: [
                      Expanded(
                        child: _QuickAction(
                          icon: Icons.call_rounded,
                          label: 'Appeler',
                          subtitle: hasPhone
                              ? visit.patientPhone!.trim()
                              : 'Indisponible',
                          badge: 0,
                          background: AppColors.successContainer,
                          foreground: AppColors.onSuccessContainer,
                          enabled: hasPhone && !_updatingStatus,
                          semanticsLabel: hasPhone
                              ? 'Appeler le patient au ${visit.patientPhone!.trim()}'
                              : 'Numéro de téléphone indisponible',
                          onTap: () => _callPhone(visit.patientPhone!),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _QuickAction(
                          icon: Icons.navigation_rounded,
                          label: 'Itinéraire',
                          subtitle: visit.city?.trim().isNotEmpty == true
                              ? visit.city!.trim()
                              : (hasMaps
                                    ? 'Voir sur la carte'
                                    : 'Indisponible'),
                          badge: 0,
                          background: AppColors.primaryLight,
                          foreground: AppColors.primaryDark,
                          enabled: hasMaps && !_updatingStatus,
                          semanticsLabel: hasMaps
                              ? 'Ouvrir l’itinéraire dans Google Maps'
                              : 'Adresse indisponible',
                          onTap: () => _openMaps(visit),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _QuickAction(
                          icon: Icons.chat_bubble_rounded,
                          label: visit.isClosed ? 'Discussion' : 'Discuter',
                          subtitle: visit.unreadMessagesCount > 0
                              ? '${_badgeLabel(visit.unreadMessagesCount)} non lu(s)'
                              : 'Messages',
                          badge: visit.unreadMessagesCount,
                          background: AppColors.primaryLight,
                          foreground: AppColors.primaryDark,
                          enabled: !_updatingStatus,
                          semanticsLabel:
                              'Ouvrir la discussion avec le patient',
                          onTap: () => _openChat(visit),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 3 ── Patient
                _EntranceItem(
                  index: 2,
                  child: ClinigooCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionHeader(
                          icon: Icons.person_rounded,
                          iconBackground: AppColors.primaryLight,
                          iconForeground: AppColors.primaryDark,
                          title: 'Patient / Bénéficiaire',
                        ),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _PatientAvatar(name: visit.patientName),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    visit.patientName,
                                    style: AppTextStyles.h3.copyWith(
                                      fontSize: 17,
                                    ),
                                  ),
                                  if (genderAge != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      genderAge,
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                  if (visit.patientRelationship != null &&
                                      visit.patientRelationship!
                                          .trim()
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      'Lien : ${visit.patientRelationship!.trim()}',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                  if (hasPhone) ...[
                                    const SizedBox(height: 6),
                                    Semantics(
                                      button: true,
                                      label:
                                          'Appeler le patient au ${visit.patientPhone!.trim()}',
                                      child: InkWell(
                                        onTap: _updatingStatus
                                            ? null
                                            : () => _callPhone(
                                                visit.patientPhone!,
                                              ),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.phone_rounded,
                                              size: 14,
                                              color: AppColors.primaryDark,
                                            ),
                                            const SizedBox(width: 5),
                                            Flexible(
                                              child: Text(
                                                visit.patientPhone!.trim(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.bodySmall
                                                    .copyWith(
                                                      color:
                                                          AppColors.primaryDark,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (visit.patientConditions != null &&
                            visit.patientConditions!.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _InfoNote(
                            icon: Icons.warning_amber_rounded,
                            label: 'Antécédents / Conditions',
                            value: visit.patientConditions!.trim(),
                            tone: _NoteTone.warning,
                          ),
                        ],
                        if (visit.patientMedicalNotes != null &&
                            visit.patientMedicalNotes!.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _InfoNote(
                            icon: Icons.medical_information_rounded,
                            label: 'Notes médicales',
                            value: visit.patientMedicalNotes!.trim(),
                            tone: _NoteTone.info,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 4 ── Adresse
                _EntranceItem(
                  index: 3,
                  child: ClinigooCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionHeader(
                          icon: Icons.location_on_rounded,
                          iconBackground: AppColors.errorContainer,
                          iconForeground: AppColors.coralDark,
                          title: 'Adresse d’intervention',
                        ),
                        const SizedBox(height: 12),
                        if (visit.addressLabel != null &&
                            visit.addressLabel!.trim().isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.label_rounded,
                                  size: 13,
                                  color: AppColors.primaryDark,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  visit.addressLabel!.trim(),
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          fullAddress.isNotEmpty
                              ? fullAddress
                              : 'Adresse non précisée',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: fullAddress.isNotEmpty
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                            fontStyle: fullAddress.isEmpty
                                ? FontStyle.italic
                                : FontStyle.normal,
                            height: 1.45,
                          ),
                        ),
                        if (fullAddress.isEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                size: 15,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Contactez le patient pour confirmer l’adresse.',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (visit.addressInstructions != null &&
                            visit.addressInstructions!.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _InfoNote(
                            icon: Icons.directions_walk_rounded,
                            label: 'Instructions d’accès',
                            value: visit.addressInstructions!.trim(),
                            tone: _NoteTone.neutral,
                          ),
                        ],
                        if (hasMaps) ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 50,
                                  child: FilledButton.icon(
                                    onPressed: _updatingStatus
                                        ? null
                                        : () => _openMaps(visit),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primaryLight,
                                      foregroundColor: AppColors.primaryDark,
                                      disabledBackgroundColor: AppColors
                                          .primaryLight
                                          .withValues(alpha: 0.5),
                                      disabledForegroundColor:
                                          AppColors.textMuted,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: AppRadius.sm,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.map_rounded,
                                      size: 19,
                                    ),
                                    label: Text(
                                      'Ouvrir dans Google Maps',
                                      style: AppTextStyles.buttonMedium
                                          .copyWith(
                                            color: _updatingStatus
                                                ? AppColors.textMuted
                                                : AppColors.primaryDark,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Semantics(
                                button: true,
                                label: 'Copier l’adresse',
                                child: Tooltip(
                                  message: 'Copier l’adresse',
                                  child: SizedBox(
                                    width: 50,
                                    height: 50,
                                    child: Material(
                                      color: AppColors.surfaceVariant,
                                      borderRadius: AppRadius.sm,
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: () => _copyText(
                                          fullAddress,
                                          'Adresse copiée dans le presse-papiers',
                                        ),
                                        child: const Icon(
                                          Icons.content_copy_rounded,
                                          size: 20,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 5 ── Description & notes
                _EntranceItem(
                  index: 4,
                  child: ClinigooCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionHeader(
                          icon: Icons.description_rounded,
                          iconBackground: AppColors.primaryLight,
                          iconForeground: AppColors.primaryDark,
                          title: 'Description & notes',
                        ),
                        const SizedBox(height: 12),
                        if (visit.serviceDescription != null &&
                            visit.serviceDescription!.trim().isNotEmpty) ...[
                          _InfoNote(
                            icon: Icons.medical_services_rounded,
                            label: 'À propos du soin',
                            value: visit.serviceDescription!.trim(),
                            tone: _NoteTone.neutral,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (visit.description != null &&
                            visit.description!.trim().isNotEmpty)
                          _InfoNote(
                            icon: Icons.notes_rounded,
                            label: 'Description de la demande',
                            value: visit.description!.trim(),
                            tone: _NoteTone.neutral,
                          )
                        else if (visit.serviceDescription == null ||
                            visit.serviceDescription!.trim().isEmpty)
                          Text(
                            'Aucune description supplémentaire fournie par le patient.',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textMuted,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        if (visit.requestNotes != null &&
                            visit.requestNotes!.trim().isNotEmpty &&
                            visit.requestNotes!.trim() !=
                                visit.description?.trim()) ...[
                          const SizedBox(height: 10),
                          _InfoNote(
                            icon: Icons.sticky_note_2_rounded,
                            label: 'Notes complémentaires',
                            value: visit.requestNotes!.trim(),
                            tone: _NoteTone.info,
                          ),
                        ],
                        if (visit.notes != null &&
                            visit.notes!.trim().isNotEmpty &&
                            visit.notes!.trim() != visit.requestNotes?.trim() &&
                            visit.notes!.trim() !=
                                visit.description?.trim()) ...[
                          const SizedBox(height: 10),
                          _InfoNote(
                            icon: Icons.edit_note_rounded,
                            label: 'Notes de la visite',
                            value: visit.notes!.trim(),
                            tone: _NoteTone.info,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // 6 ── Documents
                if (visit.documents.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _EntranceItem(
                    index: 5,
                    child: ClinigooCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionHeader(
                            icon: Icons.attach_file_rounded,
                            iconBackground: AppColors.primaryLight,
                            iconForeground: AppColors.primaryDark,
                            title: 'Documents joints',
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${visit.documents.length}',
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...List.generate(visit.documents.length, (i) {
                            final doc = visit.documents[i];
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: i == visit.documents.length - 1 ? 0 : 8,
                              ),
                              child: _DocRow(
                                doc: doc,
                                onTap: () => _openDocument(doc),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                ],

                // ── Visit review card (rate client & visit, or display submitted review)
                if (visit.canReview) ...[
                  const SizedBox(height: AppSpacing.md),
                  ClinigooCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFD97706),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Évaluer le patient et la visite',
                                    style: AppTextStyles.h4,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Partagez votre retour sur cette intervention.',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        AppButton(
                          label: 'Donner mon avis',
                          icon: Icons.rate_review_outlined,
                          onPressed: () async {
                            final reviewed = await showProVisitReviewSheet(
                              context,
                              visit: visit,
                            );
                            if (reviewed && mounted) {
                              ref.invalidate(
                                proVisitDetailProvider(widget.visitId),
                              );
                              ref.invalidate(proVisitsProvider);
                              _showSnack('Merci pour votre évaluation !');
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ] else if (visit.myReview != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  ClinigooCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Votre évaluation',
                              style: AppTextStyles.h4,
                            ),
                            const Spacer(),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i < visit.myReview!.rating
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 18,
                                  color: const Color(0xFFF59E0B),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (visit.myReview!.comment != null &&
                            visit.myReview!.comment!.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            visit.myReview!.comment!.trim(),
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        // ── Sticky bottom bar ──────────────────────────────────────────
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 340),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.12),
                end: Offset.zero,
              ).animate(anim),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey('bottom_bar_${visit.status}'),
            child: _buildBottomBar(visit),
          ),
        ),
      ],
    );
  }

  Widget _buildHero({
    required ProVisit visit,
    required List<Color> gradientColors,
    required String statusLabel,
    required IconData statusIcon,
    required String dateLabel,
    required String? timeLabel,
    required String? durationLabel,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeInOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppRadius.lg,
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: AppRadius.lg,
        child: Stack(
          children: [
            // Décoration d’arrière-plan
            Positioned(
              top: -46,
              right: -30,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              bottom: -60,
              left: -24,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 320),
                        switchInCurve: Curves.easeOutBack,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.85, end: 1.0)
                                .animate(anim),
                            child: child,
                          ),
                        ),
                        child: Container(
                          key: ValueKey('status_pill_${visit.status}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(statusIcon, size: 14, color: Colors.white),
                              const SizedBox(width: 5),
                              Text(
                                statusLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Copier la référence ${visit.reference}',
                        child: InkWell(
                          onTap: () => _copyText(
                            visit.reference,
                            'Référence copiée dans le presse-papiers',
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    visit.reference,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.92,
                                      ),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.content_copy_rounded,
                                  size: 12,
                                  color: Colors.white.withValues(alpha: 0.75),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          _formatPrice(visit.price),
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    visit.serviceName,
                    style: AppTextStyles.h2.copyWith(
                      color: Colors.white,
                      fontSize: 21,
                    ),
                  ),
                  if (visit.professionName != null &&
                      visit.professionName!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      visit.professionName!.trim(),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _MetaChip(
                        icon: Icons.calendar_today_rounded,
                        text: dateLabel,
                      ),
                      if (timeLabel != null)
                        _MetaChip(
                          icon: Icons.access_time_filled_rounded,
                          text: timeLabel,
                        ),
                      if (durationLabel != null)
                        _MetaChip(
                          icon: Icons.timer_outlined,
                          text: durationLabel,
                        ),
                      if (visit.urgent)
                        _MetaChip(
                          icon: Icons.bolt_rounded,
                          text: 'Urgent',
                          background: AppColors.coral,
                        ),
                    ],
                  ),
                  if (!visit.isCancelled) ...[
                    const SizedBox(height: 16),
                    Container(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                    const SizedBox(height: 14),
                    _StatusTimeline(visit: visit),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(ProVisit visit) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    if (visit.isClosed) {
      final isCompleted = visit.isCompleted;
      final dateText = _shortDateTime(isCompleted ? visit.completedAt : null);
      return Container(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md + bottomInset,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.97),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140E2F3D),
              blurRadius: 18,
              offset: Offset(0, -6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppColors.successContainer
                    : AppColors.errorContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isCompleted ? Icons.check_rounded : Icons.close_rounded,
                size: 22,
                color: isCompleted
                    ? AppColors.onSuccessContainer
                    : AppColors.errorDark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isCompleted ? 'Visite terminée' : 'Visite annulée',
                    style: AppTextStyles.labelMedium.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    dateText.isNotEmpty
                        ? '$dateText • Discussion clôturée'
                        : 'Discussion clôturée',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _updatingStatus ? null : () => _openChat(visit),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
              ),
              child: const Text('Discussion'),
            ),
          ],
        ),
      );
    }

    final isInProgress = visit.isInProgress;
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm + bottomInset,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.97),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140E2F3D),
            blurRadius: 18,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    onPressed: _updatingStatus ? null : () => _openChat(visit),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryLight,
                      foregroundColor: AppColors.primaryDark,
                      disabledBackgroundColor: AppColors.primaryLight
                          .withValues(alpha: 0.5),
                      disabledForegroundColor: AppColors.textMuted,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_rounded,
                          size: 18,
                          color: _updatingStatus
                              ? AppColors.textMuted
                              : AppColors.primaryDark,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Chat',
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.buttonMedium.copyWith(
                              color: _updatingStatus
                                  ? AppColors.textMuted
                                  : AppColors.primaryDark,
                            ),
                          ),
                        ),
                        if (visit.unreadMessagesCount > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.coral,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _badgeLabel(visit.unreadMessagesCount),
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
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: _updatingStatus
                        ? null
                        : () => _updateStatus(
                            visit,
                            isInProgress ? 'completed' : 'in_progress',
                          ),
                    style: FilledButton.styleFrom(
                      backgroundColor: isInProgress
                          ? AppColors.success
                          : AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          (isInProgress
                                  ? AppColors.success
                                  : AppColors.primaryDark)
                              .withValues(alpha: 0.65),
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
                    ),
                    icon: _updatingStatus
                        ? const SizedBox(
                            width: 19,
                            height: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.3,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            isInProgress
                                ? Icons.task_alt_rounded
                                : Icons.play_arrow_rounded,
                            size: 20,
                          ),
                    label: Text(
                      _updatingStatus
                          ? 'Mise à jour…'
                          : (isInProgress
                                ? 'Terminer la visite'
                                : 'Démarrer la visite'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.buttonMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (!isInProgress) ...[
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 44,
              child: TextButton.icon(
                onPressed: _updatingStatus
                    ? null
                    : () => _updateStatus(visit, 'cancelled'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.coralDark,
                  backgroundColor: AppColors.errorLight,
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.sm),
                ),
                icon: const Icon(Icons.cancel_outlined, size: 17),
                label: Text(
                  'Annuler la visite',
                  style: AppTextStyles.buttonMedium.copyWith(
                    color: AppColors.coralDark,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Animations ─────────────────────────────────────────────────────────

/// Apparition en fondu + glissement léger, décalée par section.
class _EntranceItem extends StatelessWidget {
  const _EntranceItem({required this.child, required this.index});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 340 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 14),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

// ── Hero pieces ────────────────────────────────────────────────────────

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text, this.background});

  final IconData icon;
  final String text;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background ?? Colors.white.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Timeline horizontale : Programmée → En cours → Terminée.
class _StatusTimeline extends StatelessWidget {
  const _StatusTimeline({required this.visit});

  final ProVisit visit;

  @override
  Widget build(BuildContext context) {
    final currentIndex = switch (visit.status) {
      'in_progress' => 1,
      'completed' => 2,
      _ => 0,
    };

    const labels = ['Programmée', 'En cours', 'Terminée'];
    final sublabels = [
      _fmt(visit.scheduledAt),
      _fmt(visit.startedAt),
      _fmt(visit.completedAt),
    ];
    const stepIcons = [
      Icons.event_available_rounded,
      Icons.play_arrow_rounded,
      Icons.task_alt_rounded,
    ];

    return Semantics(
      label:
          'Progression : ${labels[currentIndex]}'
          '${sublabels[currentIndex].isNotEmpty ? ', ${sublabels[currentIndex]}' : ''}',
      child: ExcludeSemantics(
        child: Column(
          children: [
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0)
                    Expanded(
                      child: Container(
                        height: 2.5,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.30),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: AnimatedFractionallySizedBox(
                            duration: const Duration(milliseconds: 460),
                            curve: Curves.easeOutCubic,
                            widthFactor: i <= currentIndex ? 1.0 : 0.0,
                            child: Container(
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        ),
                      ),
                    ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 360),
                    curve: Curves.easeOutCubic,
                    width: i == currentIndex ? 29 : 27,
                    height: i == currentIndex ? 29 : 27,
                    decoration: BoxDecoration(
                      color: i <= currentIndex
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                      border: i == currentIndex
                          ? Border.all(
                              color: Colors.white.withValues(alpha: 0.55),
                              width: 3,
                            )
                          : null,
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      transitionBuilder: (child, anim) => ScaleTransition(
                        scale: anim,
                        child: child,
                      ),
                      child: Icon(
                        i <= currentIndex ? Icons.check_rounded : stepIcons[i],
                        key: ValueKey('step_${i}_${i <= currentIndex}'),
                        size: 14,
                        color: i <= currentIndex
                            ? AppColors.primaryDark
                            : Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          labels[i],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: i <= currentIndex
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.65),
                            fontSize: 12,
                            fontWeight: i == currentIndex
                                ? FontWeight.w900
                                : FontWeight.w700,
                          ),
                        ),
                        if (sublabels[i].isNotEmpty)
                          Text(
                            sublabels[i],
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.65),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _fmt(DateTime? d) {
    if (d == null) return '';
    String p2(int v) => v.toString().padLeft(2, '0');
    return '${p2(d.day)}/${p2(d.month)} · ${p2(d.hour)}h${p2(d.minute)}';
  }
}

// ── Quick actions ──────────────────────────────────────────────────────

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.badge,
    required this.background,
    required this.foreground,
    required this.enabled,
    required this.semanticsLabel,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final int badge;
  final Color background;
  final Color foreground;
  final bool enabled;
  final String semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticsLabel,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Material(
          color: AppColors.surface,
          borderRadius: AppRadius.lg,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
              decoration: BoxDecoration(
                borderRadius: AppRadius.lg,
                border: Border.all(
                  color: AppColors.border.withValues(alpha: 0.7),
                ),
                boxShadow: AppShadows.soft,
              ),
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: background,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 20, color: foreground),
                      ),
                      if (badge > 0)
                        Positioned(
                          top: -3,
                          right: -8,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 18),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.coral,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              badge > 99 ? '99+' : '$badge',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelMedium.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: enabled
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Section pieces ─────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.iconBackground,
    required this.iconForeground,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconBackground,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconForeground, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.h4,
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _PatientAvatar extends StatelessWidget {
  const _PatientAvatar({required this.name});

  final String name;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.25),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Text(
          _initials,
          style: AppTextStyles.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

enum _NoteTone { neutral, info, warning }

/// Encadré d’information teinté selon sa nature (remplace les boîtes grises).
class _InfoNote extends StatelessWidget {
  const _InfoNote({
    required this.icon,
    required this.label,
    required this.value,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final String value;
  final _NoteTone tone;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color border) = switch (tone) {
      _NoteTone.warning => (
        AppColors.warningContainer.withValues(alpha: 0.55),
        AppColors.onWarningContainer,
        AppColors.warning.withValues(alpha: 0.35),
      ),
      _NoteTone.info => (
        AppColors.infoContainer.withValues(alpha: 0.6),
        AppColors.onInfoContainer,
        AppColors.border,
      ),
      _NoteTone.neutral => (
        AppColors.surfaceVariant,
        AppColors.primaryDark,
        AppColors.border,
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.sm,
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DocRow extends StatelessWidget {
  const _DocRow({required this.doc, required this.onTap});

  final ProVisitDocument doc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color bg, Color fg, String typeLabel) = doc.isImage
        ? (
            Icons.photo_outlined,
            AppColors.primaryLight,
            AppColors.primaryDark,
            'Image',
          )
        : doc.isPdf
        ? (
            Icons.picture_as_pdf_rounded,
            AppColors.errorContainer,
            AppColors.coralDark,
            'PDF',
          )
        : (
            Icons.insert_drive_file_outlined,
            AppColors.surfaceVariant,
            AppColors.textSecondary,
            'Fichier',
          );

    return Semantics(
      button: true,
      label: 'Ouvrir le document ${doc.originalName}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: fg, size: 22),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.originalName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          typeLabel,
                          if (doc.formattedSize.isNotEmpty) doc.formattedSize,
                        ].join(' • '),
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(
                    Icons.open_in_new_rounded,
                    size: 15,
                    color: AppColors.primaryDark,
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

// ── Loading / error states ─────────────────────────────────────────────

class _SkeletonScreen extends StatelessWidget {
  const _SkeletonScreen();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Chargement des détails de la visite',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        physics: const NeverScrollableScrollPhysics(),
        children: const [
          _SkeletonBox(height: 196, radius: 20),
          SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: _SkeletonBox(height: 92, radius: 20)),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: _SkeletonBox(height: 92, radius: 20)),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: _SkeletonBox(height: 92, radius: 20)),
            ],
          ),
          SizedBox(height: AppSpacing.md),
          _SkeletonBox(height: 168, radius: 20),
          SizedBox(height: AppSpacing.md),
          _SkeletonBox(height: 140, radius: 20),
          SizedBox(height: AppSpacing.md),
          _SkeletonBox(height: 120, radius: 20),
        ],
      ),
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  const _SkeletonBox({required this.height, required this.radius});

  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 110,
              height: 14,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(7),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: 180,
              height: 18,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: 140,
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.primaryDark,
      onRefresh: onRetry,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          const SizedBox(height: 72),
          Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: AppColors.errorContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                size: 36,
                color: AppColors.errorDark,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Impossible de charger la visite',
            textAlign: TextAlign.center,
            style: AppTextStyles.h3,
          ),
          const SizedBox(height: 6),
          Text(
            'Vérifiez votre connexion, puis réessayez. '
            'Vous pouvez aussi tirer vers le bas pour actualiser.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(height: 1.5),
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: SizedBox(
              width: 200,
              child: AppButton(
                label: 'Réessayer',
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
