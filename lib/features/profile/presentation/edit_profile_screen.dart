import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/auth/models/auth_user.dart';
import '../../../core/auth/state/auth_controller.dart';
import '../../../core/auth/state/auth_providers.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/avatar_url.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../state/professional_profile_providers.dart';

/// Allows a professional to update their avatar and bio.
///
/// For already validated professionals the changes are submitted for
/// administrative approval: the currently approved profile stays visible
/// until an admin approves them, or they are discarded (with an email
/// explaining the rejection reason) when the admin rejects them.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _bioController = TextEditingController();
  final _imagePicker = ImagePicker();

  String _initialBio = '';
  File? _pickedImage;
  bool _isSubmitting = false;
  bool _allowPop = false;
  String? _errorMessage;

  static const int _maxBioLength = 2000;
  static const int _maxAvatarBytes = 5 * 1024 * 1024;
  static const List<String> _allowedAvatarExtensions = [
    'jpg',
    'jpeg',
    'png',
    'webp',
  ];

  @override
  void initState() {
    super.initState();
    final authState = ref.read(authControllerProvider);
    final user = authState is Authenticated ? authState.user : null;
    _initialBio = user?.pendingBio ?? user?.bio ?? '';
    _bioController.text = _initialBio;
    _bioController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _bioController.dispose();
    super.dispose();
  }

  bool get _bioChanged => _bioController.text.trim() != _initialBio.trim();
  bool get _hasChanges => _bioChanged || _pickedImage != null;

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final extension = picked.path.split('.').last.toLowerCase();
    if (!_allowedAvatarExtensions.contains(extension)) {
      setState(
        () => _errorMessage =
            'Format d’image non pris en charge. Utilisez JPG, PNG ou WebP.',
      );
      return;
    }

    final file = File(picked.path);
    if (await file.length() > _maxAvatarBytes) {
      setState(
        () => _errorMessage =
            'L’image est trop volumineuse. La taille maximale est de 5 Mo.',
      );
      return;
    }

    setState(() {
      _pickedImage = file;
      _errorMessage = null;
    });
  }

  void _showImageSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Text(
                  'Photo de profil',
                  style: AppTextStyles.h4.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ImageSourceOption(
                icon: Icons.photo_library_outlined,
                iconBackground: AppColors.primaryLight,
                iconColor: AppColors.primaryDark,
                title: 'Choisir depuis la galerie',
                subtitle: 'JPG, PNG ou WebP — 5 Mo maximum',
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.gallery);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              _ImageSourceOption(
                icon: Icons.photo_camera_outlined,
                iconBackground: AppColors.primaryLight,
                iconColor: AppColors.primaryDark,
                title: 'Prendre une photo',
                subtitle: 'Utiliser l’appareil photo',
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.camera);
                },
              ),
              if (_pickedImage != null) ...[
                const SizedBox(height: AppSpacing.xs),
                _ImageSourceOption(
                  icon: Icons.delete_outline_rounded,
                  iconBackground: AppColors.errorContainer,
                  iconColor: AppColors.errorDark,
                  title: 'Retirer la nouvelle image',
                  subtitle: 'Revenir à la photo actuelle',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _pickedImage = null);
                  },
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textMuted,
                  ),
                  child: const Text('Annuler'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDiscard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modifications non enregistrées'),
        content: const Text(
          'Vos modifications n’ont pas encore été envoyées. '
          'Voulez-vous les abandonner ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuer mes modifications'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorDark),
            child: const Text('Abandonner'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.pop();
    });
  }

  Future<void> _submit() async {
    if (!_hasChanges || _isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(professionalProfileRepositoryProvider)
          .submitProfileChanges(
            bio: _bioChanged ? _bioController.text.trim() : null,
            avatarFile: _pickedImage,
          );

      await ref.read(authControllerProvider.notifier).refreshProfile();

      if (!mounted) return;
      setState(() => _allowPop = true);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.message)));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.pop();
      });
    } on AppException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(
        () => _errorMessage =
            'Une erreur est survenue lors de l’envoi de vos modifications.',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  static String _initialsFor(AuthUser? user) {
    final first = user?.firstName.trim() ?? '';
    final last = user?.lastName.trim() ?? '';
    if (first.isNotEmpty && last.isNotEmpty) {
      return '${first[0]}${last[0]}'.toUpperCase();
    }
    if (first.isNotEmpty) return first[0].toUpperCase();
    return 'P';
  }

  Widget _buildAvatar(AuthUser? user) {
    final pendingAvatarUrl = user?.hasPendingChanges == true
        ? user?.pendingAvatarUrl
        : null;

    Widget image;
    if (_pickedImage != null) {
      image = Image.file(_pickedImage!, fit: BoxFit.cover);
    } else if (resolveAvatarUrl(pendingAvatarUrl) != null) {
      image = Image.network(
        resolveAvatarUrl(pendingAvatarUrl)!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildInitials(user),
      );
    } else if (resolveAvatarUrl(user?.avatarUrl) != null) {
      image = Image.network(
        resolveAvatarUrl(user!.avatarUrl)!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildInitials(user),
      );
    } else {
      image = _buildInitials(user);
    }

    final showsPendingAvatar =
        _pickedImage == null && resolveAvatarUrl(pendingAvatarUrl) != null;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkWell(
          onTap: _showImageSourceSheet,
          customBorder: const CircleBorder(),
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: AppShadows.soft,
            ),
            child: ClipOval(child: SizedBox.expand(child: image)),
          ),
        ),
        if (showsPendingAvatar)
          Positioned(
            top: 2,
            left: 2,
            child: Semantics(
              label: 'Photo en attente de validation',
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
                child: const Icon(
                  Icons.hourglass_top_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Semantics(
            button: true,
            label: 'Changer ma photo de profil',
            child: Material(
              color: AppColors.primaryDark,
              shape: const CircleBorder(),
              elevation: 3,
              shadowColor: AppColors.primaryDark.withValues(alpha: 0.35),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _showImageSourceSheet,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                  child: const Icon(
                    Icons.photo_camera_rounded,
                    size: 17,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInitials(AuthUser? user) {
    return Container(
      color: AppColors.primaryLight,
      child: Center(
        child: Text(
          _initialsFor(user),
          style: AppTextStyles.h1.copyWith(
            fontSize: 38,
            color: AppColors.primaryDark,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoBanner({
    required IconData icon,
    required String title,
    required String message,
    required Color background,
    required Color border,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: foreground),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: AppTextStyles.bodySmall.copyWith(color: foreground),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.soft,
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding ?? const EdgeInsets.all(AppSpacing.md),
        child: child,
      ),
    );
  }

  Widget _buildPill({
    required IconData icon,
    required String label,
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentityCard(AuthUser? user) {
    final displayName = user != null && user.fullName.isNotEmpty
        ? user.fullName
        : 'Professionnel de santé';
    final profession = user?.professionName?.trim().isNotEmpty == true
        ? user!.professionName!.trim()
        : 'Professionnel de santé';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.soft,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Avatar zone: gradient cover with the avatar overlapping its
          // lower edge (120px zone = 64px cover + 56px kept visible below).
          Stack(
            alignment: Alignment.topCenter,
            children: [
              const Column(
                children: [
                  SizedBox(
                    height: 64,
                    width: double.infinity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Color(0xFF0E7C8C),
                            Color(0xFF0891A8),
                            Color(0xFF5CC8D9),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 56, width: double.infinity),
                ],
              ),
              Positioned(top: 8, child: _buildAvatar(user)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  displayName,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.h3.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _buildPill(
                      icon: Icons.medical_services_outlined,
                      label: profession,
                      background: AppColors.primaryLight,
                      foreground: AppColors.onPrimaryContainer,
                    ),
                    if (user?.isValidated == true)
                      _buildPill(
                        icon: Icons.verified_rounded,
                        label: 'Compte vérifié',
                        background: AppColors.successContainer,
                        foreground: AppColors.onSuccessContainer,
                      ),
                    if (user?.hasPendingChanges == true)
                      _buildPill(
                        icon: Icons.hourglass_top_rounded,
                        label: 'Modifications en attente',
                        background: AppColors.warningContainer,
                        foreground: AppColors.onWarningContainer,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 44,
                  child: FilledButton.tonalIcon(
                    onPressed: _showImageSourceSheet,
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: const Text('Changer ma photo de profil'),
                    style: FilledButton.styleFrom(
                      foregroundColor: AppColors.primaryDark,
                      backgroundColor: AppColors.primaryLight,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (_pickedImage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Nouvelle photo sélectionnée',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.onSuccessContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState is Authenticated ? authState.user : null;
    final bioLength = _bioController.text.length;
    final bioTooLong = bioLength > _maxBioLength;

    return PopScope(
      canPop: _allowPop || !_hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _allowPop || _isSubmitting) return;
        _confirmDiscard();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Modifier mon profil')),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildIdentityCard(user),
                      const SizedBox(height: AppSpacing.md),
                      if (user?.isValidated == true) ...[
                        _buildInfoBanner(
                          icon: Icons.verified_user_outlined,
                          title: 'Validation administrative requise',
                          message: 'Votre photo et votre biographie seront soumises à l’approbation de notre équipe. Votre profil actuel reste visible jusqu’à leur validation. En cas de refus, vous recevrez un email indiquant le motif.',
                          background: AppColors.primaryLight.withValues(
                            alpha: 0.5,
                          ),
                          border: AppColors.primary.withValues(alpha: 0.35),
                          foreground: AppColors.primaryDark,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (user?.hasPendingChanges == true) ...[
                        _buildInfoBanner(
                          icon: Icons.hourglass_top_rounded,
                          title: 'Modifications en attente de validation',
                          message: user?.pendingBio != null
                              ? 'Biographie en attente : « ${user!.pendingBio} »'
                              : 'Vos modifications sont en cours de vérification par notre équipe administrative.',
                          background: AppColors.warningContainer,
                          border: AppColors.warning.withValues(alpha: 0.5),
                          foreground: AppColors.onWarningContainer,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (_errorMessage != null) ...[
                        _buildInfoBanner(
                          icon: Icons.error_outline_rounded,
                          title: 'Envoi impossible',
                          message: _errorMessage!,
                          background: AppColors.errorContainer.withValues(
                            alpha: 0.4,
                          ),
                          border: AppColors.error.withValues(alpha: 0.4),
                          foreground: AppColors.errorDark,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      _buildCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Icon(
                                    Icons.person_outline_rounded,
                                    size: 18,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    'Biographie',
                                    style: AppTextStyles.h4.copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bioTooLong
                                        ? AppColors.errorContainer
                                        : AppColors.surfaceVariant,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$bioLength/$_maxBioLength',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: bioTooLong
                                          ? AppColors.errorDark
                                          : AppColors.textMuted,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _bioController,
                              hint: 'Présentez-vous en quelques mots…',
                              helperText: 'Visible sur votre profil public par les patients.',
                              maxLines: 6,
                              textCapitalization: TextCapitalization.sentences,
                              validator: (value) {
                                if ((value?.length ?? 0) > _maxBioLength) {
                                  return 'La biographie ne peut pas dépasser $_maxBioLength caractères.';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                border: const Border(top: BorderSide(color: AppColors.border)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0D0E2F3D),
                    blurRadius: 16,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppButton(
                        label: user?.isValidated == true
                            ? 'Soumettre pour validation'
                            : 'Enregistrer',
                        icon: Icons.send_rounded,
                        isLoading: _isSubmitting,
                        loadingLabel: 'Envoi en cours…',
                        isDisabled: !_hasChanges,
                        onPressed: _submit,
                      ),
                      if (!_hasChanges && !_isSubmitting) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Modifiez votre photo ou votre biographie pour activer l’envoi.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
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

/// Tappable photo-source option row used in the image-source bottom sheet.
class _ImageSourceOption extends StatelessWidget {
  const _ImageSourceOption({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.labelMedium.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 12,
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
