import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/config/app_config.dart';
import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/app_button.dart';
import '../../visits/state/pro_visit_providers.dart';
import '../data/pro_care_request_repository.dart';
import '../domain/pro_care_request.dart';
import '../state/pro_care_request_providers.dart';

class ProCareRequestDetailScreen extends ConsumerStatefulWidget {
  const ProCareRequestDetailScreen({super.key, required this.careRequestId});

  final int careRequestId;

  @override
  ConsumerState<ProCareRequestDetailScreen> createState() =>
      _ProCareRequestDetailScreenState();
}

class _ProCareRequestDetailScreenState
    extends ConsumerState<ProCareRequestDetailScreen> {
  bool _accepting = false;
  bool _sendingOffer = false;
  bool _updatingVisitStatus = false;

  Future<void> _refresh() async {
    ref.invalidate(proCareRequestDetailProvider(widget.careRequestId));
    await ref
        .read(proCareRequestDetailProvider(widget.careRequestId).future)
        .then((_) {}, onError: (_) {});
  }

  Future<void> _openChat(ProCareRequest req) async {
    final visitId = req.visitId;
    if (visitId == null) return;
    await context.push(AppRoutes.visitChatOf(visitId));
    if (!mounted) return;
    ref.invalidate(proCareRequestDetailProvider(widget.careRequestId));
    ref.invalidate(proVisitsProvider);
    ref.invalidate(proDashboardProvider);
    ref.invalidate(proCareRequestsProvider);
  }

  Future<void> _updateVisitStatus(ProCareRequest req, String newStatus) async {
    final visitId = req.visitId;
    if (visitId == null) return;

    final (title, body, confirmLabel, confirmColor) = switch (newStatus) {
      'in_progress' => (
          'Démarrer la visite ?',
          'Le statut passera à "En cours" pour ${req.patientName}.',
          'Démarrer',
          AppColors.primaryDark,
        ),
      'completed' => (
          'Terminer la visite ?',
          'Confirmez-vous que le soin a été réalisé ? La discussion sera ensuite clôturée.',
          'Terminer',
          AppColors.success,
        ),
      'cancelled' => (
          'Annuler cette visite ?',
          'Êtes-vous sûr de vouloir annuler cette visite ? Cette action est irréversible.',
          'Annuler la visite',
          AppColors.errorDark,
        ),
      _ => ('Mettre à jour ?', '', 'Confirmer', AppColors.primaryDark),
    };

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Retour'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: confirmColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _updatingVisitStatus = true);
    try {
      await ref
          .read(proVisitRepositoryProvider)
          .updateVisitStatus(visitId, newStatus);
      ref.invalidate(proCareRequestDetailProvider(widget.careRequestId));
      ref.invalidate(proVisitsProvider);
      ref.invalidate(proDashboardProvider);
      ref.invalidate(proCareRequestsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Statut de la visite mis à jour.'),
          backgroundColor: AppColors.success,
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _updatingVisitStatus = false);
    }
  }

  Future<void> _acceptBaseRequest(ProCareRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Accepter cette demande ?'),
        content: Text(
          'Votre acceptation au tarif de ${request.basePrice.round()} MAD '
          'le ${request.date ?? "date convenue"}${request.time != null ? " à ${request.time}" : ""} '
          'sera envoyée au patient pour confirmation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _accepting = true);
    try {
      await ref
          .read(proCareRequestRepositoryProvider)
          .acceptCareRequest(request.id);
      ref.invalidate(proCareRequestDetailProvider(widget.careRequestId));
      ref.invalidate(proCareRequestsProvider);
      ref.invalidate(proDashboardProvider);
      ref.invalidate(proVisitsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Votre acceptation a été envoyée au patient pour confirmation !',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } on AppException catch (e) {
      ref.invalidate(proCareRequestDetailProvider(widget.careRequestId));
      ref.invalidate(proCareRequestsProvider);
      ref.invalidate(proDashboardProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _accepting = false);
    }
  }

  Future<void> _openMakeOfferSheet(ProCareRequest request) async {
    final basePrice = request.basePrice;
    final priceController = TextEditingController(
      text:
          request.myLatestOffer?.proposedPrice.round().toString() ??
          basePrice.round().toString(),
    );
    final messageController = TextEditingController();
    String? chosenDate = request.myLatestOffer?.proposedDate ?? request.date;
    String? chosenTime = request.myLatestOffer?.proposedTime ?? request.time;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.lg,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer.withValues(
                              alpha: 0.6,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.local_offer_rounded,
                            color: AppColors.primaryDark,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                request.myLatestOffer?.isRefused == true
                                    ? 'Faire une nouvelle offre'
                                    : 'Proposer une offre',
                                style: AppTextStyles.h3.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Tarif initial : ${basePrice.round()} MAD',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Proposed Price + quick adjustment chips
                    Text(
                      'Tarif proposé (MAD)',
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: AppTextStyles.h3.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: InputDecoration(
                        hintText: '${basePrice.round()}',
                        suffixText: 'MAD',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                    if (basePrice > 0) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final pct in [-10, 0, 10, 20])
                            ActionChip(
                              label: Text(
                                pct == 0
                                    ? 'Base (${basePrice.round()})'
                                    : '${pct > 0 ? "+" : ""}$pct%',
                                style: AppTextStyles.labelSmall.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              backgroundColor: AppColors.primaryContainer
                                  .withValues(alpha: 0.45),
                              side: BorderSide.none,
                              onPressed: () {
                                final adjusted = (basePrice * (1 + pct / 100))
                                    .round();
                                setSheetState(() {
                                  priceController.text = '$adjusted';
                                });
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),

                    // Date & Time pickers
                    Text(
                      'Créneau proposé',
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryLight,
                              foregroundColor: AppColors.primaryDark,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () async {
                              final now = DateTime.now();
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: chosenDate != null
                                    ? (DateTime.tryParse(chosenDate!) ?? now)
                                    : now,
                                firstDate: now,
                                lastDate: now.add(const Duration(days: 365)),
                              );
                              if (picked != null) {
                                final y = picked.year.toString().padLeft(
                                  4,
                                  '0',
                                );
                                final m = picked.month.toString().padLeft(
                                  2,
                                  '0',
                                );
                                final d = picked.day.toString().padLeft(2, '0');
                                setSheetState(() => chosenDate = '$y-$m-$d');
                              }
                            },
                            icon: const Icon(
                              Icons.calendar_today_rounded,
                              size: 16,
                            ),
                            label: Text(chosenDate ?? 'Date'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryLight,
                              foregroundColor: AppColors.primaryDark,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: ctx,
                                initialTime: TimeOfDay.now(),
                              );
                              if (picked != null) {
                                final hh = picked.hour.toString().padLeft(
                                  2,
                                  '0',
                                );
                                final mm = picked.minute.toString().padLeft(
                                  2,
                                  '0',
                                );
                                setSheetState(() => chosenTime = '$hh:$mm');
                              }
                            },
                            icon: const Icon(
                              Icons.access_time_rounded,
                              size: 16,
                            ),
                            label: Text(chosenTime ?? 'Heure'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Message
                    Text(
                      'Message pour le patient (optionnel)',
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: messageController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Ex: Disponible à ce créneau avec tout le matériel requis.',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    AppButton(
                      label: 'Envoyer mon offre',
                      icon: Icons.send_rounded,
                      onPressed: () => Navigator.of(ctx).pop(true),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (submitted != true || !mounted) return;
    final parsedPrice = double.tryParse(priceController.text.trim());
    if (parsedPrice == null || parsedPrice < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez saisir un tarif valide.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _sendingOffer = true);
    try {
      await ref
          .read(proCareRequestRepositoryProvider)
          .makeOffer(
            careRequestId: request.id,
            proposedPrice: parsedPrice,
            proposedDate: chosenDate,
            proposedTime: chosenTime,
            message: messageController.text.trim(),
          );
      ref.invalidate(proCareRequestDetailProvider(widget.careRequestId));
      ref.invalidate(proCareRequestsProvider);
      ref.invalidate(proDashboardProvider);
      ref.invalidate(proVisitsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Votre offre a été envoyée au patient !'),
          backgroundColor: AppColors.success,
        ),
      );
    } on AppException catch (e) {
      ref.invalidate(proCareRequestDetailProvider(widget.careRequestId));
      ref.invalidate(proCareRequestsProvider);
      ref.invalidate(proDashboardProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _sendingOffer = false);
    }
  }

  String _resolveUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final base = AppConfig.baseUrl.replaceAll(RegExp(r'/$'), '');
    final path = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$base$path';
  }

  Future<void> _openExternalUrl(String rawUrl) async {
    final resolved = _resolveUrl(rawUrl);
    final uri = Uri.tryParse(resolved);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible d\'ouvrir ce document.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _callPhone(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    await launchUrl(uri);
  }

  Future<void> _openInMaps(ProCareRequest req) async {
    final fullAddress = [
      req.addressLine,
      req.city,
    ].where((e) => e != null && e.trim().isNotEmpty).join(', ');

    final Uri uri;
    if (req.latitude != null && req.longitude != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${req.latitude},${req.longitude}',
      );
    } else if (fullAddress.isNotEmpty) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(fullAddress)}',
      );
    } else {
      return;
    }

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible d\'ouvrir Google Maps.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _openImagePreview(ProCareRequestDocument doc) {
    final url = _resolveUrl(doc.url);
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    doc.originalName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Ouvrir dans le navigateur',
                  onPressed: () => _openExternalUrl(doc.url),
                  icon: const Icon(
                    Icons.open_in_new_rounded,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
                ),
                color: Colors.black,
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const SizedBox(
                        height: 240,
                        child: Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      );
                    },
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 220,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white70,
                              size: 42,
                            ),
                            SizedBox(height: 8),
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String message,
    String? helper,
    required String primaryLabel,
    required IconData primaryIcon,
    required VoidCallback onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xl,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.lg,
            boxShadow: AppShadows.card,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 34, color: iconColor),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTextStyles.h3,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              if (helper != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  helper,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: primaryLabel,
                icon: primaryIcon,
                onPressed: onPrimary,
              ),
              if (secondaryLabel != null && onSecondary != null) ...[
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: onSecondary,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryDark,
                  ),
                  child: Text(secondaryLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(proCareRequestDetailProvider(widget.careRequestId), (
      previous,
      next,
    ) {
      final nowUnavailable = next.valueOrNull is ProCareRequestUnavailable;
      final wasUnavailable = previous?.valueOrNull is ProCareRequestUnavailable;
      if ((nowUnavailable && !wasUnavailable) ||
          (next.hasError && !(previous?.hasError ?? false))) {
        // Purge stale cached care request cards from lists/dashboard if the
        // request was cancelled or is no longer available.
        ref.invalidate(proCareRequestsProvider);
        ref.invalidate(proDashboardProvider);
      }
    });

    final detailAsync = ref.watch(
      proCareRequestDetailProvider(widget.careRequestId),
    );
    final availableRequest = switch (detailAsync.valueOrNull) {
      ProCareRequestAvailable(:final request) => request,
      _ => null,
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Détails de la demande',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.dashboard);
            }
          },
        ),
        actions: [
          if (availableRequest != null &&
              availableRequest.isAssignedToMe &&
              availableRequest.visitId != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                tooltip: 'Discussion',
                onPressed: () => _openChat(availableRequest),
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: AppColors.primaryDark,
                    ),
                    if (availableRequest.hasUnreadMessages)
                      Positioned(
                        top: -3,
                        right: -4,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.coral,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: detailAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
          error: (err, _) => _buildStatusCard(
            icon: Icons.wifi_off_rounded,
            iconBg: AppColors.primaryLight,
            iconColor: AppColors.primaryDark,
            title: 'Impossible de charger la demande',
            message: err is AppException
                ? err.message
                : 'Vérifiez votre connexion internet et réessayez.',
            primaryLabel: 'Réessayer',
            primaryIcon: Icons.refresh_rounded,
            onPrimary: _refresh,
            secondaryLabel: 'Retour aux demandes',
            onSecondary: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.dashboard);
              }
            },
          ),
          data: (result) {
            if (result is ProCareRequestUnavailable) {
              return _buildStatusCard(
                icon: result.isCancelled
                    ? Icons.event_busy_rounded
                    : Icons.archive_outlined,
                iconBg: result.isCancelled
                    ? AppColors.errorLight
                    : AppColors.primaryLight,
                iconColor: result.isCancelled
                    ? AppColors.coralDark
                    : AppColors.primaryDark,
                title: result.isCancelled
                    ? 'Demande annulée'
                    : 'Demande indisponible',
                message: result.message,
                helper: 'Votre liste des demandes a été actualisée.',
                primaryLabel: 'Retour aux demandes',
                primaryIcon: Icons.arrow_back_rounded,
                onPrimary: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.dashboard);
                  }
                },
              );
            }

            final req = (result as ProCareRequestAvailable).request;
            final latestOffer = req.myLatestOffer;
            final hasDescription =
                req.description != null && req.description!.trim().isNotEmpty;
            final hasNotes =
                req.notes != null &&
                req.notes!.trim().isNotEmpty &&
                req.notes!.trim() != req.description?.trim();

            return Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.xl,
                      ),
                      children: [
                        // 1. Gradient Hero Card
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 360),
                          switchInCurve: Curves.easeOutCubic,
                          child: KeyedSubtree(
                            key: ValueKey('hero_${req.status}_${req.urgent}'),
                            child: _HeroCareRequestCard(req: req),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 2. Offer status banner (Ping-pong feedback)
                        AnimatedSize(
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 320),
                            switchInCurve: Curves.easeOutCubic,
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, -0.08),
                                  end: Offset.zero,
                                ).animate(anim),
                                child: child,
                              ),
                            ),
                            child: latestOffer != null
                                ? Padding(
                                    key: ValueKey(
                                      'offer_${latestOffer.id}_${latestOffer.status}',
                                    ),
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.md,
                                    ),
                                    child: _OfferStatusCard(offer: latestOffer),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),

                        // 3. Bénéficiaire Card (Name, Age, Sexe, Relationship, Medical info)
                        _BeneficiaryCard(
                          req: req,
                          onCallPhone:
                              req.patientPhone != null &&
                                  req.patientPhone!.isNotEmpty
                              ? () => _callPhone(req.patientPhone!)
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 4. Description & Notes Card
                        _InfoSection(
                          title: 'Description de la demande',
                          icon: Icons.description_rounded,
                          accentColor: const Color(0xFF0284C7),
                          accentBg: const Color(0xFFE0F2FE),
                          children: [
                            if (hasDescription)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Text(
                                  req.description!.trim(),
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.textPrimary,
                                    height: 1.5,
                                  ),
                                ),
                              )
                            else
                              Row(
                                children: [
                                  Icon(
                                    Icons.notes_rounded,
                                    size: 18,
                                    color: AppColors.textMuted,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Aucune description supplémentaire fournie par le patient.',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: AppColors.textMuted,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            if (hasNotes) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFFDE68A),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.sticky_note_2_rounded,
                                      size: 16,
                                      color: Color(0xFFB45309),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        req.notes!.trim(),
                                        style: AppTextStyles.bodySmall.copyWith(
                                          color: const Color(0xFF92400E),
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 5. Documents & Ordonnances Card
                        _DocumentsSection(
                          documents: req.documents,
                          resolveUrl: _resolveUrl,
                          onTapImage: _openImagePreview,
                          onOpenDocument: (doc) => _openExternalUrl(doc.url),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // 6. Schedule & Address Card
                        _ScheduleAndLocationCard(
                          req: req,
                          onOpenMaps:
                              (req.latitude != null && req.longitude != null) ||
                                  (req.addressLine != null &&
                                      req.addressLine!.trim().isNotEmpty) ||
                                  (req.city != null &&
                                      req.city!.trim().isNotEmpty)
                              ? () => _openInMaps(req)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),

                // Sticky Bottom Actions (only if still available / unassigned)
                if (req.isAvailable && latestOffer?.isPending == true)
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md + MediaQuery.paddingOf(context).bottom,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x140F172A),
                          blurRadius: 18,
                          offset: Offset(0, -6),
                        ),
                      ],
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: AppRadius.md,
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.hourglass_top_rounded,
                            size: 18,
                            color: AppColors.primaryDark,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Offre déjà envoyée · En attente du patient',
                              style: AppTextStyles.labelMedium.copyWith(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (req.isAvailable)
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md + MediaQuery.paddingOf(context).bottom,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x140F172A),
                          blurRadius: 18,
                          offset: Offset(0, -6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: (_accepting || _sendingOffer)
                                ? null
                                : () => _openMakeOfferSheet(req),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryLight,
                              foregroundColor: AppColors.primaryDark,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadius.md,
                              ),
                            ),
                            icon: const Icon(
                              Icons.local_offer_outlined,
                              size: 18,
                              color: AppColors.primaryDark,
                            ),
                            label: Text(
                              latestOffer?.isRefused == true
                                  ? 'Nouvelle offre'
                                  : 'Faire une offre',
                              style: AppTextStyles.labelMedium.copyWith(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AppButton(
                            label: 'Accepter',
                            icon: Icons.check_circle_outline_rounded,
                            isLoading: _accepting,
                            onPressed: _sendingOffer
                                ? null
                                : () => _acceptBaseRequest(req),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Sticky Bottom Actions for assigned visit (Chat + Visit status actions)
                if (req.isAssignedToMe && req.visitId != null)
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md + MediaQuery.paddingOf(context).bottom,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x140F172A),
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
                            // Chat button with unread badge
                            Expanded(
                              child: FilledButton.tonal(
                                onPressed: _updatingVisitStatus
                                    ? null
                                    : () => _openChat(req),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primaryLight,
                                  foregroundColor: AppColors.primaryDark,
                                  minimumSize: const Size(0, 54),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadius.md,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 18,
                                      color: AppColors.primaryDark,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        req.isVisitClosed
                                            ? 'Discussion'
                                            : 'Chat',
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.buttonMedium
                                            .copyWith(
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                    ),
                                    if (req.hasUnreadMessages) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.coral,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          '${req.unreadMessagesCount}',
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
                            if (!req.isVisitClosed) ...[
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                flex: 2,
                                child: AppButton(
                                  label: req.effectiveVisitStatus ==
                                          'in_progress'
                                      ? 'Terminer la visite'
                                      : 'Démarrer la visite',
                                  icon: req.effectiveVisitStatus ==
                                          'in_progress'
                                      ? Icons.task_alt_rounded
                                      : Icons.play_arrow_rounded,
                                  isLoading: _updatingVisitStatus,
                                  onPressed: () => _updateVisitStatus(
                                    req,
                                    req.effectiveVisitStatus == 'in_progress'
                                        ? 'completed'
                                        : 'in_progress',
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (!req.isVisitClosed) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _updatingVisitStatus
                                ? null
                                : () => _updateVisitStatus(req, 'cancelled'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.coralDark,
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(
                              Icons.cancel_outlined,
                              size: 16,
                            ),
                            label: Text(
                              'Annuler la visite',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.coralDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeroCareRequestCard extends StatelessWidget {
  const _HeroCareRequestCard({required this.req});

  final ProCareRequest req;

  @override
  Widget build(BuildContext context) {
    final gradientColors = req.isAssignedToMe
        ? const [Color(0xFF047857), Color(0xFF059669), Color(0xFF10B981)]
        : const [Color(0xFF005F78), Color(0xFF008EB0), Color(0xFF00B4D8)];

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: (req.isAssignedToMe ? AppColors.success : AppColors.primary)
                .withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -28,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 24,
            bottom: -36,
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        req.reference,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (req.isAssignedToMe)
                      const _HeroBadge(
                        text: 'Assignée à vous',
                        icon: Icons.verified_rounded,
                        color: Color(0xFF047857),
                      )
                    else if (req.urgent)
                      const _HeroBadge(
                        text: 'Urgent',
                        icon: Icons.bolt_rounded,
                        color: Color(0xFFDC2626),
                      )
                    else
                      const _HeroBadge(
                        text: 'Disponible',
                        icon: Icons.schedule_rounded,
                        color: AppColors.primaryDark,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  req.serviceName,
                  style: AppTextStyles.h2.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${req.displayPrice.round()} MAD',
                      style: AppTextStyles.h1.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 30,
                      ),
                    ),
                    if (req.serviceDurationMinutes != null) ...[
                      const SizedBox(width: 10),
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${req.serviceDurationMinutes} min',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (req.date != null && req.date!.isNotEmpty)
                      _HeroMetaPill(
                        icon: Icons.calendar_today_rounded,
                        label: req.date!,
                      ),
                    if (req.time != null && req.time!.isNotEmpty)
                      _HeroMetaPill(
                        icon: Icons.access_time_filled_rounded,
                        label: req.time!,
                      ),
                    if (req.city != null && req.city!.isNotEmpty)
                      _HeroMetaPill(
                        icon: Icons.location_on_rounded,
                        label: req.city!,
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

class _HeroMetaPill extends StatelessWidget {
  const _HeroMetaPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BeneficiaryCard extends StatelessWidget {
  const _BeneficiaryCard({required this.req, this.onCallPhone});

  final ProCareRequest req;
  final VoidCallback? onCallPhone;

  String _formatGender(String? raw) {
    final g = (raw ?? '').trim().toLowerCase();
    return switch (g) {
      'male' || 'm' || 'homme' || 'masculin' => 'Homme',
      'female' || 'f' || 'femme' || 'féminin' || 'feminin' => 'Femme',
      _ => 'Non renseigné',
    };
  }

  IconData _genderIcon(String? raw) {
    final g = (raw ?? '').trim().toLowerCase();
    return switch (g) {
      'male' || 'm' || 'homme' || 'masculin' => Icons.male_rounded,
      'female' ||
      'f' ||
      'femme' ||
      'féminin' ||
      'feminin' => Icons.female_rounded,
      _ => Icons.wc_rounded,
    };
  }

  Color _genderColor(String? raw) {
    final g = (raw ?? '').trim().toLowerCase();
    return switch (g) {
      'male' || 'm' || 'homme' || 'masculin' => const Color(0xFF0369A1),
      'female' ||
      'f' ||
      'femme' ||
      'féminin' ||
      'feminin' => const Color(0xFFBE185D),
      _ => AppColors.textSecondary,
    };
  }

  Color _genderBg(String? raw) {
    final g = (raw ?? '').trim().toLowerCase();
    return switch (g) {
      'male' || 'm' || 'homme' || 'masculin' => const Color(0xFFE0F2FE),
      'female' ||
      'f' ||
      'femme' ||
      'féminin' ||
      'feminin' => const Color(0xFFFCE7F3),
      _ => const Color(0xFFF1F5F9),
    };
  }

  String _formatRelationship(String? raw) {
    final r = (raw ?? '').trim().toLowerCase();
    return switch (r) {
      'self' || 'moi-même' || 'moi-meme' => 'Patient lui-même',
      'parent' => 'Parent',
      'child' || 'enfant' => 'Enfant',
      'spouse' || 'conjoint' => 'Conjoint(e)',
      'other' || 'autre' => 'Proche',
      '' => 'Bénéficiaire',
      _ => raw!.trim(),
    };
  }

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

  @override
  Widget build(BuildContext context) {
    final genderLabel = _formatGender(req.patientGender);
    final ageLabel = req.patientAge != null
        ? '${req.patientAge} ans'
        : 'Non renseigné';

    return _InfoSection(
      title: 'Bénéficiaire du soin',
      icon: Icons.person_rounded,
      accentColor: AppColors.primaryDark,
      accentBg: AppColors.primaryContainer.withValues(alpha: 0.6),
      children: [
        // Identity Header
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF007796), Color(0xFF00A8CC)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Center(
                child: Text(
                  _initials(req.patientName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    req.patientName,
                    style: AppTextStyles.h4.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _formatRelationship(req.patientRelationship),
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (onCallPhone != null)
              IconButton(
                tooltip: 'Appeler le patient',
                onPressed: onCallPhone,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.successContainer,
                  foregroundColor: AppColors.success,
                ),
                icon: const Icon(Icons.phone_rounded, size: 20),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // Age & Sexe Visual Tiles
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F9FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBAE6FD)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.cake_outlined,
                        size: 18,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Âge',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ageLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _genderBg(req.patientGender),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _genderColor(req.patientGender)
                        .withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _genderIcon(req.patientGender),
                        size: 19,
                        color: _genderColor(req.patientGender),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sexe',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            genderLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        if (req.patientPhone != null && req.patientPhone!.isNotEmpty) ...[
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.phone_outlined,
            label: 'Téléphone',
            value: req.patientPhone!,
          ),
        ],

        if ((req.patientMedicalNotes != null &&
                req.patientMedicalNotes!.trim().isNotEmpty) ||
            (req.patientConditions != null &&
                req.patientConditions!.trim().isNotEmpty)) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFECDD3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.medical_information_rounded,
                  size: 18,
                  color: Color(0xFFBE123C),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Antécédents & notes médicales',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: const Color(0xFF9F1239),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (req.patientConditions?.trim() case final conditions?
                          when conditions.isNotEmpty)
                        Text(
                          conditions,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: const Color(0xFF881337),
                            height: 1.45,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DocumentsSection extends StatelessWidget {
  const _DocumentsSection({
    required this.documents,
    required this.resolveUrl,
    required this.onTapImage,
    required this.onOpenDocument,
  });

  final List<ProCareRequestDocument> documents;
  final String Function(String) resolveUrl;
  final void Function(ProCareRequestDocument) onTapImage;
  final void Function(ProCareRequestDocument) onOpenDocument;

  @override
  Widget build(BuildContext context) {
    return _InfoSection(
      title: 'Documents & ordonnances',
      icon: Icons.attach_file_rounded,
      accentColor: const Color(0xFF7C3AED),
      accentBg: const Color(0xFFEDE9FE),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: documents.isNotEmpty
              ? const Color(0xFFEDE9FE)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '${documents.length}',
          style: AppTextStyles.labelSmall.copyWith(
            color: documents.isNotEmpty
                ? const Color(0xFF6D28D9)
                : AppColors.textMuted,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      children: [
        if (documents.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.folder_open_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Aucun document ou ordonnance joint à cette demande.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: documents.map((doc) {
              final resolved = resolveUrl(doc.url);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () =>
                      doc.isImage ? onTapImage(doc) : onOpenDocument(doc),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        if (doc.isImage && resolved.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              resolved,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 48,
                                height: 48,
                                color: const Color(0xFFE0F2FE),
                                child: const Icon(
                                  Icons.image_outlined,
                                  color: Color(0xFF0284C7),
                                ),
                              ),
                            ),
                          )
                        else
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: doc.isPdf
                                  ? const Color(0xFFFEE2E2)
                                  : const Color(0xFFEDE9FE),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              doc.isPdf
                                  ? Icons.picture_as_pdf_rounded
                                  : Icons.insert_drive_file_rounded,
                              color: doc.isPdf
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF6D28D9),
                              size: 24,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doc.originalName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.labelMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  doc.isImage
                                      ? 'Image • Appuyer pour agrandir'
                                      : (doc.isPdf ? 'PDF' : 'Document'),
                                  if (doc.formattedSize.isNotEmpty)
                                    doc.formattedSize,
                                ].join(' • '),
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Icon(
                            doc.isImage
                                ? Icons.visibility_outlined
                                : Icons.open_in_new_rounded,
                            size: 17,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _ScheduleAndLocationCard extends StatelessWidget {
  const _ScheduleAndLocationCard({required this.req, this.onOpenMaps});

  final ProCareRequest req;
  final VoidCallback? onOpenMaps;

  @override
  Widget build(BuildContext context) {
    final fullAddress = [
      req.addressLine,
      req.city,
    ].where((e) => e != null && e.trim().isNotEmpty).join(', ');

    return _InfoSection(
      title: 'Date, heure & adresse',
      icon: Icons.location_on_rounded,
      accentColor: const Color(0xFF059669),
      accentBg: const Color(0xFFD1FAE5),
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Date',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      req.date ?? 'Non spécifiée',
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Heure',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      req.time ?? 'Non spécifiée',
                      style: AppTextStyles.labelMedium.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.place_rounded,
                  size: 18,
                  color: Color(0xFF059669),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      req.addressLabel != null && req.addressLabel!.isNotEmpty
                          ? req.addressLabel!
                          : 'Adresse d\'intervention',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fullAddress.isNotEmpty
                          ? fullAddress
                          : 'Adresse non renseignée',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (req.addressInstructions != null &&
                        req.addressInstructions!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        req.addressInstructions!.trim(),
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (onOpenMaps != null) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: onOpenMaps,
              style: FilledButton.styleFrom(
                foregroundColor: const Color(0xFF047857),
                backgroundColor: const Color(0xFFECFDF5),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.map_rounded, size: 18),
              label: const Text(
                'Ouvrir dans Google Maps',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({
    required this.text,
    required this.icon,
    this.color = AppColors.primaryDark,
  });

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.title,
    required this.icon,
    required this.children,
    this.accentColor = AppColors.primaryDark,
    this.accentBg,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final Color accentColor;
  final Color? accentBg;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE9EEF3)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x070F172A),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color:
                      accentBg ??
                      AppColors.primaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.h4.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: AppTextStyles.bodySmall.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfferStatusCard extends StatelessWidget {
  const _OfferStatusCard({required this.offer});

  final ProCareRequestOffer offer;

  @override
  Widget build(BuildContext context) {
    final (
      Color bg,
      Color border,
      Color fg,
      IconData icon,
      String title,
      String subtitle,
    ) = switch (offer.status) {
      'accepted' => (
        AppColors.successContainer,
        AppColors.success,
        AppColors.success,
        Icons.verified_rounded,
        'Votre offre a été acceptée',
        'Tarif convenu : ${offer.proposedPrice.round()} MAD',
      ),
      'refused' => (
        const Color(0xFFFEF2F2),
        const Color(0xFFFCA5A5),
        const Color(0xFFB91C1C),
        Icons.cancel_rounded,
        'Votre offre précédente a été refusée',
        '${offer.refusalReason != null && offer.refusalReason!.isNotEmpty ? "Motif : ${offer.refusalReason}. " : ""}Vous pouvez faire une nouvelle offre ou accepter la demande initiale.',
      ),
      _ => (
        const Color(0xFFEFF6FF),
        const Color(0xFF93C5FD),
        const Color(0xFF1D4ED8),
        Icons.hourglass_top_rounded,
        'Offre en attente de réponse du patient',
        'Tarif proposé : ${offer.proposedPrice.round()} MAD'
            '${offer.proposedDate != null ? " • ${offer.proposedDate}" : ""}'
            '${offer.proposedTime != null ? " à ${offer.proposedTime}" : ""}',
      ),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall.copyWith(color: fg),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
