import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router/app_router.dart';
import '../../../app/router/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/auth/state/auth_controller.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../../../core/location/location_providers.dart';
import '../../../core/push/push_notification_client.dart';
import '../../../core/push/push_providers.dart';
import '../../../core/realtime/reverb_notification_client.dart';
import '../../care_requests/state/pro_care_request_providers.dart';
import '../../visits/state/pro_visit_providers.dart';
import '../domain/pro_notification.dart';
import '../state/pro_notification_providers.dart';

/// Connects to Laravel Reverb whenever the professional is authenticated and
/// displays a floating top notification banner (or rich Uber/inDrive-style card
/// with live countdown bar for new care requests) on ANY screen.
class ProRealtimeNotificationOverlay extends ConsumerStatefulWidget {
  const ProRealtimeNotificationOverlay({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ProRealtimeNotificationOverlay> createState() =>
      _ProRealtimeNotificationOverlayState();
}

class _ProRealtimeNotificationOverlayState
    extends ConsumerState<ProRealtimeNotificationOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  ReverbNotificationClient? _client;
  late final PushNotificationClient _push;
  late final RouterDelegate<Object> _routerDelegate;

  /// Tapped push notification waiting for the session and the first screen.
  Map<String, dynamic>? _pendingPush;

  /// User last handed to [_push], to only react to changes.
  String? _pushSession;
  int? _connectedUserId;
  ProNotification? _activeBanner;
  bool _wasInBackground = false;
  late final AnimationController _countdownController;

  /// The professional app is only available in French.
  static const String _languageCode = 'fr';

  static const Duration _careRequestDuration = Duration(seconds: 12);
  static const Duration _defaultDuration = Duration(seconds: 6);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _routerDelegate = ref.read(appRouterProvider).routerDelegate
      ..addListener(_openPendingPush);
    _push = ref.read(pushNotificationClientProvider)
      ..listen(
        onOpened: (data) {
          _pendingPush = data;
          _openPendingPush();
        },
        onForegroundMessage: _refreshAll,
      );
    _countdownController = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && mounted) {
          setState(() => _activeBanner = null);
        }
      });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _routerDelegate.removeListener(_openPendingPush);
    _countdownController.dispose();
    _client?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _wasInBackground = true;
    } else if (state == AppLifecycleState.resumed && _wasInBackground) {
      _wasInBackground = false;
      if (_client == null) return;
      _refreshAll();
      _client?.reconnectNow();
    }
  }

  /// Live events are not replayed, so refetch whatever may have been missed.
  void _refreshAll() {
    if (!mounted) return;
    _registerForPush();
    _syncLocation();
    ref.invalidate(proNotificationsProvider);
    ref.invalidate(proDashboardProvider);
    ref.invalidate(proCareRequestsProvider);
    ref.invalidate(proVisitsProvider);
    ref.invalidate(proCareRequestDetailProvider);
    ref.invalidate(proVisitDetailProvider);
  }

  void _syncPush(AuthState authState) {
    final userId = _connectedUserId;
    if (userId != null) {
      if (_pushSession == '$userId') return;
      _pushSession = '$userId';
      _registerForPush();
      _syncLocation();
      _openPendingPush();
    } else if (authState is Unauthenticated && _pushSession != '') {
      _pushSession = '';
      _push.forget();
    }
  }

  void _registerForPush() {
    if (_connectedUserId != null) {
      _push.register(_languageCode);
    }
  }

  /// Reports the professional's last device location, quietly in the
  /// background. Throttled and failure-silent inside [ProLocationSync].
  void _syncLocation() {
    if (_connectedUserId != null) {
      unawaited(ref.read(proLocationSyncProvider).syncOnAppOpen());
    }
  }

  /// Opens the tapped push notification once its recipient is signed in and
  /// the app has left the splash and login screens.
  void _openPendingPush() {
    // The router may be in the middle of a navigation.
    Future.microtask(() {
      final data = _pendingPush;
      final userId = _connectedUserId;
      if (!mounted || data == null || userId == null) return;

      final config = ref.read(appRouterProvider).routerDelegate.currentConfiguration;
      final path = config.uri.path;
      if (config.isEmpty ||
          path == AppRoutes.splash ||
          path == AppRoutes.login) {
        return;
      }

      _pendingPush = null;
      if (data['user_id']?.toString() != '$userId') return;

      final notification = ProNotification.fromJson({
        'id': data['notification_id'],
        'type': data['type'],
        'data': data,
      });
      _markReadQuietly(notification.id);
      final visitId = notification.visitId;
      if (visitId != null) {
        ref.read(proVisitChatRefreshSignalProvider(visitId).notifier).state++;
      }
      _openTarget(notification);
    });
  }

  void _syncConnection(AuthState authState) {
    final userId = authState is Authenticated
        ? int.tryParse(authState.user.id)
        : null;

    if (userId == _connectedUserId) return;

    _client?.dispose();
    _client = null;
    _connectedUserId = userId;

    if (userId == null) {
      _dismissBanner();
      return;
    }

    final dio = ref.read(apiClientProvider).dio;
    _client = ReverbNotificationClient(
      dio: dio,
      userId: userId,
      onNotificationPayload: _onNotificationArrived,
      onSubscribed: _refreshAll,
    )..start();
  }

  void _onNotificationArrived(Map<String, dynamic> payload) {
    if (!mounted) return;
    final notification = ProNotification.fromJson(payload);
    final careRequestId = notification.careRequestId;
    final visitId = notification.visitId;

    // 1. Always refresh list & dashboard providers in real time
    ref.invalidate(proNotificationsProvider);
    ref.invalidate(proDashboardProvider);
    ref.invalidate(proCareRequestsProvider);
    ref.invalidate(proVisitsProvider);

    // 2. Refresh the exact affected detail / chat screen if currently mounted
    if (careRequestId != null) {
      ref.invalidate(proCareRequestDetailProvider(careRequestId));
    }
    if (visitId != null) {
      ref.invalidate(proVisitDetailProvider(visitId));
      ref.read(proVisitChatRefreshSignalProvider(visitId).notifier).state++;
    }

    // 3. Smart screen-aware handling: if the pro is already viewing the affected
    // screen, update it in place without popping up a redundant banner.
    final router = ref.read(appRouterProvider);
    if (_isAt(AppRoutes.notifications)) {
      return;
    }

    final viewingThisChat =
        visitId != null && _isAt(AppRoutes.visitChatOf(visitId));
    final viewingThisVisit =
        visitId != null && _isAt(AppRoutes.visitDetailOf(visitId));
    final viewingThisCareRequest = careRequestId != null &&
        _isAt(AppRoutes.careRequestDetailOf(careRequestId));

    if (notification.type == 'message' && viewingThisChat) {
      _markReadQuietly(notification.id);
      return;
    }

    if (viewingThisCareRequest) {
      _markReadQuietly(notification.id);
      if (notification.type == 'offer_accepted' && visitId != null) {
        router.pushReplacement(AppRoutes.visitDetailOf(visitId));
      }
      return;
    }

    if (viewingThisVisit && notification.type != 'message') {
      _markReadQuietly(notification.id);
      return;
    }

    HapticFeedback.mediumImpact();

    final duration = notification.type == 'new_care_request'
        ? _careRequestDuration
        : _defaultDuration;

    setState(() => _activeBanner = notification);
    _countdownController
      ..stop()
      ..duration = duration
      ..value = 1.0
      ..reverse();
  }

  bool _isAt(String target) {
    final config = ref.read(appRouterProvider).routerDelegate.currentConfiguration;
    final topPath =
        config.isNotEmpty ? config.last.matchedLocation : config.uri.path;
    return topPath == target || config.uri.path == target;
  }

  Future<void> _markReadQuietly(int notificationId) async {
    try {
      await ref
          .read(proNotificationRepositoryProvider)
          .markRead(notificationId);
      ref.invalidate(proNotificationsProvider);
    } catch (_) {}
  }

  void _dismissBanner() {
    _countdownController.stop();
    if (_activeBanner != null && mounted) {
      setState(() => _activeBanner = null);
    }
  }

  Future<void> _openBanner(ProNotification notification) async {
    _dismissBanner();
    try {
      await ref
          .read(proNotificationRepositoryProvider)
          .markRead(notification.id);
      ref.invalidate(proNotificationsProvider);
    } catch (_) {}

    if (mounted) _openTarget(notification);
  }

  /// Opens the screen a notification is about.
  void _openTarget(ProNotification notification) {
    final visitId = notification.visitId;
    final careRequestId = notification.careRequestId;

    if (notification.type == 'message' && visitId != null) {
      _pushOnce(AppRoutes.visitChatOf(visitId));
      return;
    }
    if (visitId != null &&
        (notification.type == 'offer_accepted' ||
            notification.type.startsWith('visit_'))) {
      _pushOnce(AppRoutes.visitDetailOf(visitId));
      return;
    }
    if (careRequestId != null && notification.opensCareRequest) {
      _pushOnce(AppRoutes.careRequestDetailOf(careRequestId));
      return;
    }
    _pushOnce(AppRoutes.notifications);
  }

  void _pushOnce(String location) {
    if (!_isAt(location)) ref.read(appRouterProvider).push(location);
  }

  (IconData, Color) _styleForType(String type) {
    return switch (type) {
      'new_care_request' => (
          Icons.medical_services_rounded,
          AppColors.primaryDark,
        ),
      'offer_accepted' => (Icons.check_circle_rounded, AppColors.success),
      'offer_refused' || 'offer_not_selected' => (Icons.do_not_disturb_alt_rounded, AppColors.warning),
      'care_request_cancelled' || 'visit_cancelled' => (
          Icons.cancel_rounded,
          AppColors.coralDark,
        ),
      'message' => (Icons.chat_bubble_rounded, AppColors.primary),
      _ => (Icons.notifications_active_rounded, AppColors.primaryDark),
    };
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncConnection(authState);
      _syncPush(authState);
    });

    final banner = _activeBanner;
    final topPadding = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        widget.child,
        if (banner != null)
          Positioned(
            top: topPadding + 10,
            left: AppSpacing.md,
            right: AppSpacing.md,
            child: TweenAnimationBuilder<double>(
              key: ValueKey('pro_banner_anim_${banner.id}'),
              tween: Tween(begin: -1.0, end: 0.0),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => Transform.translate(
                offset: Offset(0, value * 48),
                child: Opacity(
                  opacity: (1.0 + value).clamp(0.0, 1.0),
                  child: child,
                ),
              ),
              child: Dismissible(
                key: ValueKey('pro_banner_${banner.id}'),
                direction: DismissDirection.up,
                onDismissed: (_) => _dismissBanner(),
                child: banner.type == 'new_care_request'
                    ? _IncomingCareRequestCard(
                        notification: banner,
                        countdown: _countdownController,
                        totalSeconds: _careRequestDuration.inSeconds,
                        onAcceptTap: () => _openBanner(banner),
                        onDismiss: _dismissBanner,
                      )
                    : _CompactBannerCard(
                        notification: banner,
                        style: _styleForType(banner.type),
                        countdown: _countdownController,
                        onTap: () => _openBanner(banner),
                        onClose: _dismissBanner,
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Uber / inDrive-style rich incoming care request card with a smooth countdown
/// progress bar, price pill, location/schedule info, and quick action buttons.
class _IncomingCareRequestCard extends StatelessWidget {
  const _IncomingCareRequestCard({
    required this.notification,
    required this.countdown,
    required this.totalSeconds,
    required this.onAcceptTap,
    required this.onDismiss,
  });

  final ProNotification notification;
  final Animation<double> countdown;
  final int totalSeconds;
  final VoidCallback onAcceptTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final data = notification.data;
    final isUrgent = data['urgent'] == true;
    final serviceName = data['service_name']?.toString().trim().isNotEmpty == true
        ? data['service_name'].toString().trim()
        : notification.title;
    final priceRaw = double.tryParse(data['price']?.toString() ?? '');
    final priceLabel =
        priceRaw != null && priceRaw > 0 ? '${priceRaw.round()} DH' : null;
    final city = data['city']?.toString().trim();
    final addressLine = data['address_line']?.toString().trim();
    final locationText = [
      if (addressLine != null && addressLine.isNotEmpty) addressLine,
      if (city != null && city.isNotEmpty) city,
    ].join(', ');

    final date = data['date']?.toString().trim();
    final time = data['time']?.toString().trim();
    final scheduleText = isUrgent && (time == null || time.isEmpty)
        ? 'Intervention immédiate'
        : [
            if (date != null && date.isNotEmpty) date,
            if (time != null && time.isNotEmpty) time,
          ].join(' · ');

    final accentColor = isUrgent ? AppColors.coralDark : AppColors.primaryDark;
    final badgeBg = isUrgent ? AppColors.errorLight : AppColors.primaryLight;

    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.22),
            width: 1.3,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2B0E2F3D),
              blurRadius: 28,
              offset: Offset(0, 12),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Smooth Uber/inDrive countdown progress bar at the top edge
            AnimatedBuilder(
              animation: countdown,
              builder: (context, _) {
                return LinearProgressIndicator(
                  value: countdown.value.clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: accentColor.withValues(alpha: 0.12),
                  valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top pill row: URGENT / NOUVELLE DEMANDE + remaining seconds + close
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isUrgent
                                  ? Icons.bolt_rounded
                                  : Icons.medical_services_rounded,
                              size: 14,
                              color: accentColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isUrgent ? 'URGENT' : 'NOUVELLE DEMANDE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: accentColor,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      AnimatedBuilder(
                        animation: countdown,
                        builder: (context, _) {
                          final remaining =
                              (countdown.value * totalSeconds).ceil().clamp(0, totalSeconds);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${remaining}s',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: accentColor,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: onDismiss,
                        borderRadius: BorderRadius.circular(999),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Service title + price pill
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          serviceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.h4.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (priceLabel != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            priceLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Location & Schedule metadata
                  if (locationText.isNotEmpty || scheduleText.isNotEmpty)
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        if (scheduleText.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 14,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                scheduleText,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        if (locationText.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 14,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 4),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 190),
                                child: Text(
                                  locationText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    )
                  else
                    Text(
                      notification.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),

                  const SizedBox(height: 12),

                  // Action buttons (borderless FilledButtons — no OutlinedButton)
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: FilledButton(
                            onPressed: onDismiss,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFF1F5F9),
                              foregroundColor: AppColors.textSecondary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Ignorer',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 44,
                          child: FilledButton.icon(
                            onPressed: onAcceptTap,
                            style: FilledButton.styleFrom(
                              backgroundColor: accentColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Voir la demande',
                              style: TextStyle(fontWeight: FontWeight.w800),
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
      ),
    );
  }
}

class _CompactBannerCard extends StatelessWidget {
  const _CompactBannerCard({
    required this.notification,
    required this.style,
    required this.countdown,
    required this.onTap,
    required this.onClose,
  });

  final ProNotification notification;
  final (IconData, Color) style;
  final Animation<double> countdown;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = style;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: color.withValues(alpha: 0.28),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x220E2F3D),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, color: color, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            notification.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            notification.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onClose,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.textMuted,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              AnimatedBuilder(
                animation: countdown,
                builder: (context, _) => LinearProgressIndicator(
                  value: countdown.value.clamp(0.0, 1.0),
                  minHeight: 3.5,
                  backgroundColor: color.withValues(alpha: 0.10),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
