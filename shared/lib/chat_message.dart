class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.claimId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.createdAt,
  });
  final int id;
  final int claimId;
  final int senderId;
  final String senderName;
  final String text;
  final DateTime createdAt;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as int,
    claimId: json['claimId'] as int,
    senderId: json['senderId'] as int,
    senderName: json['senderName'] as String,
    text: json['text'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'claimId': claimId,
    'senderId': senderId,
    'senderName': senderName,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
  };
}
