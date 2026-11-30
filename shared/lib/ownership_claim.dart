enum ClaimStatus {
  pending('Offen'),
  accepted('Angenommen'),
  rejected('Abgelehnt');

  const ClaimStatus(this.label);
  final String label;
}

class OwnershipClaim {
  const OwnershipClaim({
    required this.id,
    required this.itemId,
    required this.itemTitle,
    required this.claimantId,
    required this.claimantName,
    required this.message,
    required this.status,
    required this.createdAt,
    required this.canReview,
    this.reply,
    this.reviewedAt,
    this.reviewerName,
    this.creatorId,
    this.creatorName,
    this.canChat = false,
    this.returnedAt,
    this.canConfirmReturn = false,
  });

  final int id;
  final int itemId;
  final String itemTitle;
  final int claimantId;
  final String claimantName;
  final String message;
  final ClaimStatus status;
  final DateTime createdAt;
  final bool canReview;
  final String? reply;
  final DateTime? reviewedAt;
  final String? reviewerName;
  final int? creatorId;
  final String? creatorName;
  final bool canChat;
  final DateTime? returnedAt;
  final bool canConfirmReturn;

  factory OwnershipClaim.fromJson(Map<String, dynamic> json) => OwnershipClaim(
    id: json['id'] as int,
    itemId: json['itemId'] as int,
    itemTitle: json['itemTitle'] as String,
    claimantId: json['claimantId'] as int,
    claimantName: json['claimantName'] as String,
    message: json['message'] as String,
    status: ClaimStatus.values.byName(json['status'] as String),
    createdAt: DateTime.parse(json['createdAt'] as String),
    canReview: json['canReview'] as bool,
    reply: json['reply'] as String?,
    reviewedAt: json['reviewedAt'] == null
        ? null
        : DateTime.parse(json['reviewedAt'] as String),
    reviewerName: json['reviewerName'] as String?,
    creatorId: json['creatorId'] as int?,
    creatorName: json['creatorName'] as String?,
    canChat: json['canChat'] as bool? ?? false,
    returnedAt: json['returnedAt'] == null
        ? null
        : DateTime.parse(json['returnedAt'] as String),
    canConfirmReturn: json['canConfirmReturn'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'itemId': itemId,
    'itemTitle': itemTitle,
    'claimantId': claimantId,
    'claimantName': claimantName,
    'message': message,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'canReview': canReview,
    'reply': reply,
    'reviewedAt': reviewedAt?.toIso8601String(),
    'reviewerName': reviewerName,
    'creatorId': creatorId,
    'creatorName': creatorName,
    'canChat': canChat,
    'returnedAt': returnedAt?.toIso8601String(),
    'canConfirmReturn': canConfirmReturn,
  };
}
