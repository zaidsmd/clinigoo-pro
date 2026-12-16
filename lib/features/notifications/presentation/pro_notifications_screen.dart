import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/clinigoo_ui_components.dart';
import '../domain/pro_notification.dart';
import '../state/pro_notification_providers.dart';

class ProNotificationsScreen extends ConsumerWidget {
  const ProNotificationsScreen({super.key});

  Future<void> _handleTap(
    BuildContext context,
    WidgetRef ref,
    ProNotification notification,
  ) async {
    if (!notification.read) {
      try {
        await ref
            .read(proNotificationRepositoryProvider)
            .markRead(notification.id);
      } catch (_) {}
      ref.invalidate(proNotificationsProvider);
    }

    if (!context.mounted) return;

    final visitId = notification.visitId;
    final careRequestId = notification.careRequestId;

    if (notification.type == 'message' && visitId != null) {
      await context.push(AppRoutes.visitChatOf(visitId));
      ref.invalidate(proNotificationsProvider);
      return;
    }

    if (visitId != null &&
        (notification.type == 'offer_accepted' ||
            notification.type.startsWith('visit_'))) {
      await context.push(AppRoutes.visitDetailOf(visitId));
      ref.invalidate(proNotificationsProvider);
      return;
    }

    if (careRequestId != null && notification.opensCareRequest) {
      await context.push(AppRoutes.careRequestDetailOf(careRequestId));
      ref.invalidate(proNotificationsProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(proNotificationsProvider);
    final hasUnread = (asyncData.valueOrNull?.unreadCount ?? 0) > 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  ClinigooIconButton(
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('Notifications', style: AppTextStyles.h2),
                  ),
                  if (hasUnread)
                    TextButton(
                      onPressed: () async {
                        try {
                          await ref
                              .read(proNotificationRepositoryProvider)
                              .markAllRead();
                        } catch (_) {}
                        ref.invalidate(proNotificationsProvider);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryDark,
                      ),
                      child: const Text(
                        'Tout lire',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: asyncData.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primaryDark),
                ),
                error: (err, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppRadius.lg,
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                              color: AppColors.errorLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.notifications_off_outlined,
                              size: 30,
                              color: AppColors.coralDark,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Impossible de charger les notifications',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.h4,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            err.toString(),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          AppButton(
                            label: 'Réessayer',
                            icon: Icons.refresh_rounded,
                            onPressed: () =>
                                ref.invalidate(proNotificationsProvider),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                data: (data) => RefreshIndicator(
                  color: AppColors.primaryDark,
                  onRefresh: () async {
                    ref.invalidate(proNotificationsProvider);
                    await ref
                        .read(proNotificationsProvider.future)
                        .then((_) {}, onError: (_) {});
                  },
                  child: data.items.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          children: [
                            const SizedBox(height: 90),
                            Center(
                              child: Container(
                                width: 76,
                                height: 76,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryLight,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.notifications_none_rounded,
                                  size: 36,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Aucune notification',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.h3,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Vous serez averti ici des nouvelles demandes, réponses à vos offres et messages.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.xs,
                            AppSpacing.lg,
                            AppSpacing.xxl,
                          ),
                          itemCount: data.items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final item = data.items[index];
                            return _ProNotificationCard(
                              notification: item,
                              onTap: () => _handleTap(context, ref, item),
                            );
                          },
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProNotificationCard extends StatelessWidget {
  const _ProNotificationCard({
    required this.notification,
    required this.onTap,
  });

  final ProNotification notification;
  final VoidCallback onTap;

  (IconData, Color) _styleForType(String type) {
    return switch (type) {
      'new_care_request' => (Icons.medical_services_outlined, AppColors.primaryDark),
      'offer_accepted' => (Icons.check_circle_outline_rounded, AppColors.success),
      'offer_refused' || 'offer_not_selected' => (Icons.do_not_disturb_alt_rounded, AppColors.warning),
      'care_request_cancelled' || 'visit_cancelled' => (
          Icons.cancel_outlined,
          AppColors.coralDark,
        ),
      'message' => (Icons.chat_bubble_outline_rounded, AppColors.primary),
      _ => (Icons.notifications_active_outlined, AppColors.primaryDark),
    };
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'À l’instant';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min';
    if (diff.inHours < 24) return '${diff.inHours} h';
    if (diff.inDays < 7) return '${diff.inDays} j';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _styleForType(notification.type);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: notification.read
                ? AppColors.surface.withValues(alpha: 0.92)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F0E2F3D),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
            border: notification.read
                ? null
                : Border.all(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    width: 1.2,
                  ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 22, color: color),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: notification.read
                                  ? FontWeight.w600
                                  : FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _relativeTime(notification.createdAt),
                          style: AppTextStyles.bodySmall.copyWith(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                        if (!notification.read) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.coral,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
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
