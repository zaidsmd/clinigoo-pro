class ProVisitDocument {
  const ProVisitDocument({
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

  factory ProVisitDocument.fromJson(Map<String, dynamic> json) {
    return ProVisitDocument(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      originalName: json['original_name']?.toString() ?? 'Document',
      mimeType: json['mime_type']?.toString(),
      fileSize: int.tryParse(json['file_size']?.toString() ?? ''),
      url: json['url']?.toString() ?? '',
    );
  }
}

class ProVisitReview {
  const ProVisitReview({
    required this.id,
    required this.rating,
    this.comment,
    this.createdAt,
  });

  final int id;
  final int rating;
  final String? comment;
  final DateTime? createdAt;

  factory ProVisitReview.fromJson(Map<String, dynamic> json) {
    return ProVisitReview(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      rating: int.tryParse(json['rating']?.toString() ?? '0') ?? 0,
      comment: json['comment']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class ProVisit {
  const ProVisit({
    required this.id,
    required this.careRequestId,
    this.careRequestOfferId,
    required this.reference,
    required this.status,
    this.isClosed = false,
    this.canReview = false,
    this.myReview,
    this.unreadMessagesCount = 0,
    this.urgent = false,
    required this.price,
    this.visitDate,
    this.visitTime,
    this.scheduledAt,
    this.durationHours,
    this.description,
    this.requestNotes,
    this.notes,
    this.startedAt,
    this.completedAt,
    this.createdAt,
    this.serviceId,
    required this.serviceName,
    this.serviceDescription,
    this.serviceDurationMinutes,
    this.professionName,
    required this.patientName,
    this.patientPhone,
    this.patientGender,
    this.patientDateOfBirth,
    this.patientAge,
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
  });

  final int id;
  final int careRequestId;
  final int? careRequestOfferId;
  final String reference;
  final String status; // scheduled, in_progress, completed, cancelled
  final bool isClosed;
  final bool canReview;
  final ProVisitReview? myReview;
  final int unreadMessagesCount;
  final bool urgent;
  final double price;
  final String? visitDate;
  final String? visitTime;
  final DateTime? scheduledAt;
  final double? durationHours;
  final String? description;
  final String? requestNotes;
  final String? notes;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final int? serviceId;
  final String serviceName;
  final String? serviceDescription;
  final int? serviceDurationMinutes;
  final String? professionName;
  final String patientName;
  final String? patientPhone;
  final String? patientGender;
  final String? patientDateOfBirth;
  final int? patientAge;
  final String? patientRelationship;
  final String? patientMedicalNotes;
  final String? patientConditions;
  final String? addressLabel;
  final String? addressLine;
  final String? city;
  final String? addressInstructions;
  final double? latitude;
  final double? longitude;
  final List<ProVisitDocument> documents;

  bool get isScheduled => status == 'scheduled';
  bool get isInProgress => status == 'in_progress';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';
  bool get hasUnreadMessages => unreadMessagesCount > 0;

  factory ProVisit.fromJson(Map<String, dynamic> json) {
    final service = json['service'] as Map<String, dynamic>?;
    final profession = json['profession'] as Map<String, dynamic>?;
    final patient = json['patient'] as Map<String, dynamic>?;
    final address = json['address'] as Map<String, dynamic>?;
    final rawDocuments = json['documents'] as List<dynamic>? ?? const [];
    final myReviewJson = json['my_review'] as Map<String, dynamic>?;

    return ProVisit(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      careRequestId:
          int.tryParse(json['care_request_id']?.toString() ?? '0') ?? 0,
      careRequestOfferId:
          int.tryParse(json['care_request_offer_id']?.toString() ?? ''),
      reference: json['reference']?.toString() ?? '#${json['care_request_id']}',
      status: json['status']?.toString() ?? 'scheduled',
      isClosed: json['is_closed'] == true ||
          json['status'] == 'completed' ||
          json['status'] == 'cancelled',
      canReview: json['can_review'] == true,
      myReview:
          myReviewJson != null ? ProVisitReview.fromJson(myReviewJson) : null,
      unreadMessagesCount:
          int.tryParse(json['unread_messages_count']?.toString() ?? '0') ?? 0,
      urgent: json['urgent'] == true,
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0,
      visitDate: json['visit_date']?.toString(),
      visitTime: json['visit_time']?.toString(),
      scheduledAt: json['scheduled_at'] != null
          ? DateTime.tryParse(json['scheduled_at'].toString())
          : null,
      durationHours: json['duration_hours'] != null
          ? double.tryParse(json['duration_hours'].toString())
          : null,
      description: json['description']?.toString(),
      requestNotes: json['request_notes']?.toString(),
      notes: json['notes']?.toString(),
      startedAt: json['started_at'] != null
          ? DateTime.tryParse(json['started_at'].toString())
          : null,
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      serviceId: int.tryParse(service?['id']?.toString() ?? ''),
      serviceName: service?['name']?.toString() ?? 'Prestation de soin',
      serviceDescription: service?['description']?.toString(),
      serviceDurationMinutes:
          int.tryParse(service?['duration_minutes']?.toString() ?? ''),
      professionName: profession?['name']?.toString(),
      patientName: patient?['name']?.toString() ?? 'Patient',
      patientPhone: patient?['phone']?.toString(),
      patientGender: patient?['gender']?.toString(),
      patientDateOfBirth: patient?['date_of_birth']?.toString(),
      patientAge: int.tryParse(patient?['age']?.toString() ?? ''),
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
          .map(ProVisitDocument.fromJson)
          .toList(),
    );
  }
}

class ProVisitsPageData {
  const ProVisitsPageData({
    required this.items,
    required this.counts,
  });

  final List<ProVisit> items;
  final Map<String, int> counts;
}
