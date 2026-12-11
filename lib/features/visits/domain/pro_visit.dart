class ProVisit {
  const ProVisit({
    required this.id,
    required this.careRequestId,
    this.careRequestOfferId,
    required this.reference,
    required this.status,
    required this.price,
    this.visitDate,
    this.visitTime,
    this.scheduledAt,
    this.notes,
    this.startedAt,
    this.completedAt,
    this.createdAt,
    this.serviceId,
    required this.serviceName,
    this.serviceDurationMinutes,
    required this.patientName,
    this.patientPhone,
    this.patientGender,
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
  });

  final int id;
  final int careRequestId;
  final int? careRequestOfferId;
  final String reference;
  final String status; // scheduled, in_progress, completed, cancelled
  final double price;
  final String? visitDate;
  final String? visitTime;
  final DateTime? scheduledAt;
  final String? notes;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final int? serviceId;
  final String serviceName;
  final int? serviceDurationMinutes;
  final String patientName;
  final String? patientPhone;
  final String? patientGender;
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

  bool get isScheduled => status == 'scheduled';
  bool get isInProgress => status == 'in_progress';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  factory ProVisit.fromJson(Map<String, dynamic> json) {
    final service = json['service'] as Map<String, dynamic>?;
    final patient = json['patient'] as Map<String, dynamic>?;
    final address = json['address'] as Map<String, dynamic>?;

    return ProVisit(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      careRequestId:
          int.tryParse(json['care_request_id']?.toString() ?? '0') ?? 0,
      careRequestOfferId:
          int.tryParse(json['care_request_offer_id']?.toString() ?? ''),
      reference: json['reference']?.toString() ?? '#${json['care_request_id']}',
      status: json['status']?.toString() ?? 'scheduled',
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0,
      visitDate: json['visit_date']?.toString(),
      visitTime: json['visit_time']?.toString(),
      scheduledAt: json['scheduled_at'] != null
          ? DateTime.tryParse(json['scheduled_at'].toString())
          : null,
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
      serviceDurationMinutes:
          int.tryParse(service?['duration_minutes']?.toString() ?? ''),
      patientName: patient?['name']?.toString() ?? 'Patient',
      patientPhone: patient?['phone']?.toString(),
      patientGender: patient?['gender']?.toString(),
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
