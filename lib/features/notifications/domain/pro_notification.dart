class ProNotification {
  const ProNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
    this.data = const {},
  });

  final int id;
  final String type;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;
  final Map<String, dynamic> data;

  int? get careRequestId => int.tryParse(data['care_request_id']?.toString() ?? '');

  int? get visitId => int.tryParse(data['visit_id']?.toString() ?? '');

  /// Cancelled requests and requests given to someone else can no longer be opened.
  bool get opensCareRequest =>
      type != 'care_request_cancelled' && type != 'offer_not_selected';

  factory ProNotification.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    final dataMap = rawData is Map<String, dynamic>
        ? rawData
        : (rawData is Map
            ? rawData.map((k, v) => MapEntry(k.toString(), v))
            : const <String, dynamic>{});

    final createdRaw = json['created'] ?? json['created_at'];

    return ProNotification(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      type: json['type']?.toString() ?? 'reminder',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      createdAt: createdRaw != null
          ? DateTime.tryParse(createdRaw.toString()) ?? DateTime.now()
          : DateTime.now(),
      read: json['read'] == true || json['read_at'] != null,
      data: dataMap,
    );
  }
}

class ProNotificationsData {
  const ProNotificationsData({
    required this.items,
    required this.unreadCount,
  });

  final List<ProNotification> items;
  final int unreadCount;
}
