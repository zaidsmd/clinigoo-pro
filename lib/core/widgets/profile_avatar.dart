import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../utils/avatar_url.dart';

/// Circular professional avatar: shows the uploaded profile picture when
/// available, otherwise falls back to the user's initials.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.avatarUrl,
    required this.initials,
    this.radius = 24,
    this.backgroundColor,
    this.initialsStyle,
  });

  final String? avatarUrl;
  final String initials;
  final double radius;
  final Color? backgroundColor;
  final TextStyle? initialsStyle;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = resolveAvatarUrl(avatarUrl);

    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? AppColors.primaryLight,
      child: ClipOval(
        child: resolvedUrl != null
            ? Image.network(
                resolvedUrl,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _buildInitials(),
              )
            : _buildInitials(),
      ),
    );
  }

  Widget _buildInitials() {
    return Center(
      child: Text(
        initials,
        style:
            initialsStyle ??
            AppTextStyles.h2.copyWith(color: AppColors.primaryDark),
      ),
    );
  }
}
