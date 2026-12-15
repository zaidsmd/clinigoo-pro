class ProCareRequestOffer {
  const ProCareRequestOffer({
    required this.id,
    required this.careRequestId,
    required this.proposedPrice,
    this.proposedDate,
    this.proposedTime,
    this.message,
    required this.status,
    this.refusalReason,
    this.createdAt,
  });

  final int id;
  final int careRequestId;
  final double proposedPrice;
  final String? proposedDate;
  final String? proposedTime;
  final String? message;
  final String status; // pending, accepted, refused, cancelled
  final String? refusalReason;
  final DateTime? createdAt;

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRefused => status == 'refused';

  factory ProCareRequestOffer.fromJson(Map<String, dynamic> json) {
    return ProCareRequestOffer(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      careRequestId:
          int.tryParse(json['care_request_id']?.toString() ?? '0') ?? 0,
      proposedPrice:
          double.tryParse(json['proposed_price']?.toString() ?? '0') ?? 0,
      proposedDate: json['proposed_date']?.toString(),
      proposedTime: json['proposed_time']?.toString(),
      message: json['message']?.toString(),
      status: json['status']?.toString() ?? 'pending',
      refusalReason: json['refusal_reason']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class ProCareRequestDocument {
  const ProCareRequestDocument({
    required this.id,
    required this.originalName,
    this.mimeType,
    this.fileSize,
    required this.url,
  });

  final int id;
  final String originalName;
  final String? mimeType;
  final int? fileSize;
  final String url;

  bool get isImage {
    final mime = (mimeType ?? '').toLowerCase();
    final lowerName = originalName.toLowerCase();
    return mime.startsWith('image/') ||
        lowerName.endsWith('.jpg') ||
        lowerName.endsWith('.jpeg') ||
        lowerName.endsWith('.png') ||
        lowerName.endsWith('.webp');
  }

  bool get isPdf {
    final mime = (mimeType ?? '').toLowerCase();
    return mime.contains('pdf') || originalName.toLowerCase().endsWith('.pdf');
  }

  String get formattedSize {
    final bytes = fileSize;
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes o';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} Ko';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
  }

  factory ProCareRequestDocument.fromJson(Map<String, dynamic> json) {
    return ProCareRequestDocument(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      originalName: json['original_name']?.toString() ?? 'Document',
      mimeType: json['mime_type']?.toString(),
      fileSize: int.tryParse(json['file_size']?.toString() ?? ''),
      url: json['url']?.toString() ?? '',
    );
  }
}

class ProCareRequest {
  const ProCareRequest({
    required this.id,
    required this.reference,
    required this.status,
    required this.urgent,
    this.date,
    this.time,
    this.description,
    this.notes,
    required this.basePrice,
    this.agreedPrice,
    required this.displayPrice,
    required this.isAssignedToMe,
    required this.isAvailable,
    this.serviceId,
    required this.serviceName,
    this.serviceDurationMinutes,
    required this.patientName,
    this.patientPhone,
    this.patientGender,
    this.patientAge,
    this.patientDateOfBirth,
    this.patientRelationship,
    this.patientMedicalNotes,
    this.patientConditions,
    this.addressLabel,
    this.addressLine,
    this.city,
    this.addressInstructions,
    this.latitude,
    this.longitude,
    this.documents = const [],
    this.myLatestOffer,
    this.myOffers = const [],
    this.visitId,
    this.visitStatus,
    this.unreadMessagesCount = 0,
    this.createdAt,
  });

  final int id;
  final String reference;
  final String status;
  final bool urgent;
  final String? date;
  final String? time;
  final String? description;
  final String? notes;
  final double basePrice;
  final double? agreedPrice;
  final double displayPrice;
  final bool isAssignedToMe;
  final bool isAvailable;
  final int? serviceId;
  final String serviceName;
  final int? serviceDurationMinutes;
  final String patientName;
  final String? patientPhone;
  final String? patientGender;
  final int? patientAge;
  final String? patientDateOfBirth;
  final String? patientRelationship;
  final String? patientMedicalNotes;
  final String? patientConditions;
  final String? addressLabel;
  final String? addressLine;
  final String? city;
  final String? addressInstructions;
  final double? latitude;
  final double? longitude;
  final List<ProCareRequestDocument> documents;
  final ProCareRequestOffer? myLatestOffer;
  final List<ProCareRequestOffer> myOffers;
  final int? visitId;
  final String? visitStatus;
  final int unreadMessagesCount;
  final DateTime? createdAt;

  bool get hasUnreadMessages => unreadMessagesCount > 0;
  String get effectiveVisitStatus => visitStatus ?? status;
  bool get isVisitClosed =>
      effectiveVisitStatus == 'completed' ||
      effectiveVisitStatus == 'cancelled';

  factory ProCareRequest.fromJson(Map<String, dynamic> json) {
    final service = json['service'] as Map<String, dynamic>?;
    final patient = json['patient'] as Map<String, dynamic>?;
    final address = json['address'] as Map<String, dynamic>?;
    final latestOfferJson = json['my_latest_offer'] as Map<String, dynamic>?;
    final rawOffers = json['my_offers'] as List<dynamic>? ?? const [];
    final rawDocuments = json['documents'] as List<dynamic>? ?? const [];

    return ProCareRequest(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      reference: json['reference']?.toString() ?? '#${json['id']}',
      status: json['status']?.toString() ?? 'pending',
      urgent: json['urgent'] == true,
      date: json['date']?.toString(),
      time: json['time']?.toString(),
      description: json['description']?.toString(),
      notes: json['notes']?.toString(),
      basePrice: double.tryParse(json['base_price']?.toString() ?? '0') ?? 0,
      agreedPrice: json['agreed_price'] != null
          ? double.tryParse(json['agreed_price'].toString())
          : null,
      displayPrice:
          double.tryParse(json['display_price']?.toString() ?? '0') ?? 0,
      isAssignedToMe: json['is_assigned_to_me'] == true,
      isAvailable: json['is_available'] == true,
      serviceId: int.tryParse(service?['id']?.toString() ?? ''),
      serviceName: service?['name']?.toString() ?? 'Prestation de soin',
      serviceDurationMinutes:
          int.tryParse(service?['duration_minutes']?.toString() ?? ''),
      patientName: patient?['name']?.toString() ?? 'Patient',
      patientPhone: patient?['phone']?.toString(),
      patientGender: patient?['gender']?.toString(),
      patientAge: int.tryParse(patient?['age']?.toString() ?? ''),
      patientDateOfBirth: patient?['date_of_birth']?.toString(),
      patientRelationship: patient?['relationship']?.toString(),
      patientMedicalNotes: patient?['medical_notes']?.toString(),
      patientConditions: patient?['conditions']?.toString(),
      addressLabel: address?['label']?.toString(),
      addressLine: address?['line']?.toString(),
      city: address?['city']?.toString(),
      addressInstructions: address?['instructions']?.toString(),
      latitude: double.tryParse(address?['latitude']?.toString() ?? ''),
      longitude: double.tryParse(address?['longitude']?.toString() ?? ''),
      documents: rawDocuments
          .whereType<Map<String, dynamic>>()
          .map(ProCareRequestDocument.fromJson)
          .toList(),
      myLatestOffer: latestOfferJson != null
          ? ProCareRequestOffer.fromJson(latestOfferJson)
          : null,
      myOffers: rawOffers
          .whereType<Map<String, dynamic>>()
          .map(ProCareRequestOffer.fromJson)
          .toList(),
      visitId: int.tryParse(json['visit_id']?.toString() ?? ''),
      visitStatus: json['visit_status']?.toString(),
      unreadMessagesCount:
          int.tryParse(json['unread_messages_count']?.toString() ?? '0') ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class ProServiceFilterItem {
  const ProServiceFilterItem({required this.id, required this.name});

  final int id;
  final String name;

  factory ProServiceFilterItem.fromJson(Map<String, dynamic> json) {
    return ProServiceFilterItem(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
    );
  }
}

class ProDashboardData {
  const ProDashboardData({
    required this.upcomingCareRequests,
    required this.monthlyRevenue,
    required this.todayRequests,
    required this.pendingRequests,
    this.visitsToday = 0,
    this.offersSent = 0,
    this.averageRating,
    this.weeklyRevenue = 0,
    this.weeklyBars = const [0, 0, 0, 0, 0, 0, 0],
    required this.recentCareRequests,
    required this.services,
  });

  final List<ProCareRequest> upcomingCareRequests;
  final double monthlyRevenue;
  final int todayRequests;
  final int pendingRequests;
  final int visitsToday;
  final int offersSent;
  final double? averageRating;
  final double weeklyRevenue;
  final List<double> weeklyBars;
  final List<ProCareRequest> recentCareRequests;
  final List<ProServiceFilterItem> services;

  factory ProDashboardData.fromJson(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>? ?? const {};
    final upcoming = (json['upcoming_care_requests'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ProCareRequest.fromJson)
        .toList();
    final recent = (json['recent_care_requests'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ProCareRequest.fromJson)
        .toList();
    final services = (json['services'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ProServiceFilterItem.fromJson)
        .toList();

    final rawBars = stats['weekly_bars'] as List<dynamic>? ?? const [];
    final bars = rawBars.length == 7
        ? rawBars
            .map((e) => double.tryParse(e?.toString() ?? '0') ?? 0.0)
            .toList()
        : const <double>[0, 0, 0, 0, 0, 0, 0];

    return ProDashboardData(
      upcomingCareRequests: upcoming,
      monthlyRevenue:
          double.tryParse(stats['monthly_revenue']?.toString() ?? '0') ?? 0,
      todayRequests:
          int.tryParse(stats['today_requests']?.toString() ?? '0') ?? 0,
      pendingRequests:
          int.tryParse(stats['pending_requests']?.toString() ?? '0') ?? 0,
      visitsToday:
          int.tryParse(stats['visits_today']?.toString() ?? '0') ?? 0,
      offersSent:
          int.tryParse(stats['offers_sent']?.toString() ?? '0') ?? 0,
      averageRating: stats['average_rating'] != null
          ? double.tryParse(stats['average_rating'].toString())
          : null,
      weeklyRevenue:
          double.tryParse(stats['weekly_revenue']?.toString() ?? '0') ?? 0,
      weeklyBars: bars,
      recentCareRequests: recent,
      services: services,
    );
  }
}

class ProCareRequestsPageData {
  const ProCareRequestsPageData({
    required this.items,
    required this.services,
  });

  final List<ProCareRequest> items;
  final List<ProServiceFilterItem> services;
}
