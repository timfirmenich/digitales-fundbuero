const maxPhotoBytes = 3 * 1024 * 1024;

enum ItemCategory {
  clothing('Kleidung'),
  equipment('Ausrüstung'),
  other('Sonstiges');

  const ItemCategory(this.label);
  final String label;
}

String dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class FundItem {
  const FundItem({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.foundOn,
    required this.category,
    this.hasPhoto = false,
    this.createdBy,
    this.creatorName,
    this.ownerName,
    this.isAssigned = false,
    this.returnedAt,
  });

  final int id;
  final String title;
  final String description;
  final String location;
  final DateTime foundOn;
  final ItemCategory category;
  final bool hasPhoto;
  final int? createdBy;
  final String? creatorName;
  final String? ownerName;
  final bool isAssigned;
  final DateTime? returnedAt;
  String get status => returnedAt != null
      ? 'returned'
      : isAssigned
      ? 'assigned'
      : 'open';
  String get statusLabel => returnedAt != null
      ? 'Zurückgegeben'
      : isAssigned
      ? 'Besitzer gefunden'
      : 'Offen';

  factory FundItem.fromJson(Map<String, dynamic> json) => FundItem(
    id: json['id'] as int,
    title: json['title'] as String,
    description: json['description'] as String,
    location: json['location'] as String,
    foundOn: DateTime.parse(json['foundOn'] as String),
    category: ItemCategory.values.byName(json['category'] as String),
    hasPhoto: json['hasPhoto'] as bool? ?? false,
    createdBy: json['createdBy'] as int?,
    creatorName: json['creatorName'] as String?,
    ownerName: json['ownerName'] as String?,
    isAssigned: json['isAssigned'] as bool? ?? false,
    returnedAt: json['returnedAt'] == null
        ? null
        : DateTime.parse(json['returnedAt'] as String),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'location': location,
    'foundOn': dateOnly(foundOn),
    'category': category.name,
    'hasPhoto': hasPhoto,
    'createdBy': createdBy,
    'creatorName': creatorName,
    'ownerName': ownerName,
    'isAssigned': isAssigned,
    'returnedAt': returnedAt?.toIso8601String(),
  };
}
