class VisitMessage {
  const VisitMessage({
    required this.id,
    required this.visitId,
    required this.senderId,
    required this.senderRole,
    required this.senderName,
    required this.isMine,
    required this.body,
    this.readAt,
    this.createdAt,
  });

  final int id;
  final int visitId;
  final int senderId;
  final String senderRole;
  final String senderName;
  final bool isMine;
  final String body;
  final DateTime? readAt;
  final DateTime? createdAt;

  factory VisitMessage.fromJson(Map<String, dynamic> json) {
    return VisitMessage(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      visitId: int.tryParse(json['visit_id']?.toString() ?? '0') ?? 0,
      senderId: int.tryParse(json['sender_id']?.toString() ?? '0') ?? 0,
      senderRole: json['sender_role']?.toString() ?? 'patient',
      senderName: json['sender_name']?.toString() ?? '',
      isMine: json['is_mine'] == true,
      body: json['body']?.toString() ?? '',
      readAt: json['read_at'] != null
          ? DateTime.tryParse(json['read_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class VisitChatData {
  const VisitChatData({
    required this.visitId,
    required this.reference,
    required this.serviceName,
    required this.visitStatus,
    required this.isClosed,
    required this.canSend,
    required this.peerName,
    required this.messages,
  });

  final int visitId;
  final String reference;
  final String serviceName;
  final String visitStatus;
  final bool isClosed;
  final bool canSend;
  final String peerName;
  final List<VisitMessage> messages;

  factory VisitChatData.fromJson(Map<String, dynamic> json) {
    final peer = json['peer'] as Map<String, dynamic>?;
    final rawMsgs = json['messages'] as List<dynamic>? ?? const [];

    return VisitChatData(
      visitId: int.tryParse(json['visit_id']?.toString() ?? '0') ?? 0,
      reference: json['reference']?.toString() ?? '',
      serviceName: json['service_name']?.toString() ?? 'Soin à domicile',
      visitStatus: json['visit_status']?.toString() ?? 'scheduled',
      isClosed: json['is_closed'] == true,
      canSend: json['can_send'] != false && json['is_closed'] != true,
      peerName: peer?['name']?.toString() ?? 'Patient',
      messages: rawMsgs
          .whereType<Map<String, dynamic>>()
          .map(VisitMessage.fromJson)
          .toList(),
    );
  }
}
