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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Choisir depuis la galerie'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_camera_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Prendre une photo'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.camera);
              },
            ),
            if (_pickedImage != null)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
                title: const Text('Retirer la nouvelle image'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _pickedImage = null);
                },
              ),
          ],
        ),
      ),
    );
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.message)));
      context.pop();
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

    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        CircleAvatar(
          radius: 52,
          backgroundColor: AppColors.primaryLight,
          child: ClipOval(child: SizedBox.expand(child: image)),
        ),
        Material(
          color: AppColors.primary,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _showImageSourceSheet,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(
                Icons.photo_camera_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInitials(AuthUser? user) {
    final initial =
        (user?.firstName.isNotEmpty == true ? user!.firstName[0] : 'P')
            .toUpperCase();
    return Center(
      child: Text(
        initial,
        style: AppTextStyles.h1.copyWith(color: AppColors.primaryDark),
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
        borderRadius: AppRadius.md,
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: foreground),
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

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState is Authenticated ? authState.user : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Modifier mon profil')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: _buildAvatar(user)),
                const SizedBox(height: AppSpacing.sm),
                TextButton.icon(
                  onPressed: _showImageSourceSheet,
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Changer ma photo de profil'),
                ),
                const SizedBox(height: AppSpacing.md),
                if (user?.isValidated == true) ...[
                  _buildInfoBanner(
                    icon: Icons.verified_user_outlined,
                    title: 'Validation administrative requise',
                    message: 'Votre photo et votre biographie seront soumises à l’approbation de notre équipe. Votre profil actuel reste visible jusqu’à leur validation. En cas de refus, vous recevrez un email indiquant le motif.',
                    background: AppColors.primaryLight.withValues(alpha: 0.5),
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
                AppTextField(
                  controller: _bioController,
                  label: 'Biographie',
                  hint: 'Présentez-vous en quelques mots…',
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  validator: (value) {
                    if ((value?.length ?? 0) > _maxBioLength) {
                      return 'La biographie ne peut pas dépasser $_maxBioLength caractères.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${_bioController.text.length}/$_maxBioLength',
                  textAlign: TextAlign.end,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  _buildInfoBanner(
                    icon: Icons.error_outline_rounded,
                    title: 'Envoi impossible',
                    message: _errorMessage!,
                    background: AppColors.errorContainer.withValues(alpha: 0.4),
                    border: AppColors.error.withValues(alpha: 0.4),
                    foreground: AppColors.errorDark,
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
