class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.phone,
    this.gender,
    this.cinNumber,
    this.city,
    this.birthDate,
    this.professionId,
    this.professionName,
    this.status,
    this.bio,
    this.avatarUrl,
    this.pendingChanges,
    this.emailVerified = false,
    this.subscriptionPlanId,
    this.subscriptionPlanName,
    this.subscriptionDuration,
    this.subscriptionStatus,
    this.subscriptionExpiresAt,
    this.hasActiveSubscription = false,
    this.activeInProgressVisitId,
  });

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String role;
  final String? phone;
  final String? gender;
  final String? cinNumber;
  final String? city;
  final DateTime? birthDate;
  final int? professionId;
  final String? professionName;
  final String? status;
  final String? bio;
  final String? avatarUrl;

  /// Profile changes submitted for admin approval (bio, avatar, ...), if any.
  final Map<String, dynamic>? pendingChanges;
  final bool emailVerified;
  final int? subscriptionPlanId;
  final String? subscriptionPlanName;
  final String? subscriptionDuration;
  final String? subscriptionStatus;
  final DateTime? subscriptionExpiresAt;
  final bool hasActiveSubscription;
  final int? activeInProgressVisitId;

  bool get hasSubscription => hasActiveSubscription;
  bool get hasActiveInProgressVisit => activeInProgressVisitId != null;

  String get fullName => '$firstName $lastName'.trim();
  bool get isDraft => status == null || status == 'draft';
  bool get isPending => status == 'pending' || status == 'pending_changes';
  bool get isValidated => status == 'validated' || status == 'active';
  bool get isRejected => status == 'rejected';
  bool get hasPendingChanges =>
      pendingChanges != null && pendingChanges!.isNotEmpty;
  String? get pendingBio => pendingChanges?['bio']?.toString();
  String? get pendingAvatarUrl =>
      pendingChanges?['avatar_url']?.toString() ??
      pendingChanges?['avatar']?.toString();

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final proProfile =
        json['professional_profile'] as Map<String, dynamic>? ??
        json['professionalProfile'] as Map<String, dynamic>?;

    final profession = proProfile?['profession'] as Map<String, dynamic>?;

    return AuthUser(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      firstName:
          proProfile?['first_name']?.toString() ??
          proProfile?['firstName']?.toString() ??
          json['name']?.toString().split(' ').first ??
          '',
      lastName:
          proProfile?['last_name']?.toString() ??
          proProfile?['lastName']?.toString() ??
          (json['name']?.toString().contains(' ') == true
              ? json['name']?.toString().split(' ').sublist(1).join(' ') ?? ''
              : ''),
      role:
          json['type']?.toString() ??
          json['role']?.toString() ??
          'professional',
      phone: proProfile?['phone']?.toString() ?? json['phone']?.toString(),
      gender:
          proProfile?['gender']?.toString() ?? proProfile?['sexe']?.toString(),
      cinNumber:
          proProfile?['id_number']?.toString() ??
          proProfile?['professional_id']?.toString() ??
          proProfile?['ID']?.toString(),
      city: proProfile?['city']?.toString(),
      birthDate: proProfile?['date_of_birth'] != null
          ? DateTime.tryParse(proProfile!['date_of_birth'].toString())
          : (proProfile?['birthday'] != null
                ? DateTime.tryParse(proProfile!['birthday'].toString())
                : null),
      professionId: int.tryParse(
        proProfile?['profession_id']?.toString() ??
            profession?['id']?.toString() ??
            '',
      ),
      professionName: profession?['name']?.toString(),
      status: proProfile?['status']?.toString() ?? 'draft',
      bio: proProfile?['bio']?.toString() ?? json['bio']?.toString(),
      avatarUrl:
          proProfile?['avatar_url']?.toString() ??
          proProfile?['avatar']?.toString() ??
          json['avatar_url']?.toString() ??
          json['avatarUrl']?.toString() ??
          json['avatar']?.toString(),
      pendingChanges: _parsePendingChanges(
        proProfile?['pending_data'] ??
            proProfile?['pending_changes'] ??
            json['pending_changes'],
      ),
      emailVerified:
          json['email_verified'] == true ||
          (json['email_verified_at'] != null &&
              json['email_verified_at'].toString().isNotEmpty),
      subscriptionPlanId: int.tryParse(
        proProfile?['subscription_plan_id']?.toString() ?? '',
      ),
      subscriptionPlanName:
          (proProfile?['subscription_plan'] as Map<String, dynamic>?)?['name']
              ?.toString(),
      subscriptionDuration: proProfile?['subscription_duration']?.toString(),
      subscriptionStatus: proProfile?['subscription_status']?.toString(),
      subscriptionExpiresAt: proProfile?['subscription_expires_at'] != null
          ? DateTime.tryParse(proProfile!['subscription_expires_at'].toString())
          : null,
      hasActiveSubscription: proProfile?['has_active_subscription'] == true,
      activeInProgressVisitId: int.tryParse(
        json['active_in_progress_visit_id']?.toString() ?? '',
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'firstName': firstName,
    'lastName': lastName,
    'role': role,
    'phone': phone,
    'gender': gender,
    'cinNumber': cinNumber,
    'city': city,
    'birthDate': birthDate?.toIso8601String(),
    'professionName': professionName,
    'status': status,
    'bio': bio,
    'avatarUrl': avatarUrl,
    'pendingChanges': pendingChanges,
    'emailVerified': emailVerified,
    'activeInProgressVisitId': activeInProgressVisitId,
  };
}

Map<String, dynamic>? _parsePendingChanges(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value.isEmpty ? null : value;
  }
  if (value is Map) {
    final parsed = value.map((k, v) => MapEntry(k.toString(), v));
    return parsed.isEmpty ? null : parsed;
  }
  return null;
}
