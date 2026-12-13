/// Result of submitting avatar/bio changes for a professional profile.
///
/// When the professional is already validated, the backend queues the
/// changes for admin approval (`pending_verification`) and keeps the
/// currently approved profile unchanged until the admin decides.
class ProfileUpdateResult {
  const ProfileUpdateResult({
    required this.message,
    required this.isPendingVerification,
    this.pendingChanges,
  });

  final String message;
  final bool isPendingVerification;
  final Map<String, dynamic>? pendingChanges;

  factory ProfileUpdateResult.fromJson(Map<String, dynamic> json) {
    final rawPending = json['pending_changes'];
    return ProfileUpdateResult(
      message: json['message']?.toString() ?? 'Profil mis à jour avec succès.',
      isPendingVerification:
          json['status']?.toString() == 'pending_verification',
      pendingChanges: rawPending is Map<String, dynamic>
          ? rawPending
          : (rawPending is Map
                ? rawPending.map((k, v) => MapEntry(k.toString(), v))
                : null),
    );
  }
}
