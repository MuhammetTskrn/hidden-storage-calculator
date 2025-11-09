class VaultItem {
  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final VaultItemType type;
  final bool isLocked;
  final String? pin;
  final String? fileExtension;
  final bool isFavorite; // Favori işareti
  final String? color; // Klasör rengi (hex kod)
  final List<String> tags; // Etiketler
  final String? notes; // Notlar

  VaultItem({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.modifiedAt,
    required this.type,
    this.isLocked = false,
    this.pin,
    this.fileExtension,
    this.isFavorite = false,
    this.color,
    this.tags = const [],
    this.notes,
  });

  VaultItem copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    DateTime? modifiedAt,
    VaultItemType? type,
    bool? isLocked,
    String? pin,
    String? fileExtension,
    bool? isFavorite,
    String? color,
    List<String>? tags,
    String? notes,
  }) {
    return VaultItem(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      type: type ?? this.type,
      isLocked: isLocked ?? this.isLocked,
      pin: pin ?? this.pin,
      fileExtension: fileExtension ?? this.fileExtension,
      isFavorite: isFavorite ?? this.isFavorite,
      color: color ?? this.color,
      tags: tags ?? this.tags,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'createdAt': createdAt.toIso8601String(),
      'modifiedAt': modifiedAt.toIso8601String(),
      'type': type.name,
      'isLocked': isLocked,
      'pin': pin,
      'fileExtension': fileExtension,
      'isFavorite': isFavorite,
      'color': color,
      'tags': tags,
      'notes': notes,
    };
  }

  factory VaultItem.fromJson(Map<String, dynamic> json) {
    return VaultItem(
      id: json['id'],
      name: json['name'],
      createdAt: DateTime.parse(json['createdAt']),
      modifiedAt: DateTime.parse(json['modifiedAt']),
      type: VaultItemType.values.firstWhere((e) => e.name == json['type']),
      isLocked: json['isLocked'] ?? false,
      pin: json['pin'],
      fileExtension: json['fileExtension'],
      isFavorite: json['isFavorite'] ?? false,
      color: json['color'],
      tags: json['tags'] != null ? List<String>.from(json['tags']) : [],
      notes: json['notes'],
    );
  }
}

enum VaultItemType { folder, note }