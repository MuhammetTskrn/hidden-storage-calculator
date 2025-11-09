class TrashItem {
  final String id;
  final String originalItemId;
  final String name;
  final DateTime deletedAt;
  final DateTime permanentDeleteAt; // 10 gün sonra
  final String? parentFolderId; // Hangi klasörden silindi
  final String metadataPath; // Orijinal metadata dosyası yolu
  final String contentPath; // Orijinal içerik dosyası yolu

  TrashItem({
    required this.id,
    required this.originalItemId,
    required this.name,
    required this.deletedAt,
    required this.permanentDeleteAt,
    this.parentFolderId,
    required this.metadataPath,
    required this.contentPath,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'originalItemId': originalItemId,
      'name': name,
      'deletedAt': deletedAt.toIso8601String(),
      'permanentDeleteAt': permanentDeleteAt.toIso8601String(),
      'parentFolderId': parentFolderId,
      'metadataPath': metadataPath,
      'contentPath': contentPath,
    };
  }

  factory TrashItem.fromJson(Map<String, dynamic> json) {
    return TrashItem(
      id: json['id'],
      originalItemId: json['originalItemId'],
      name: json['name'],
      deletedAt: DateTime.parse(json['deletedAt']),
      permanentDeleteAt: DateTime.parse(json['permanentDeleteAt']),
      parentFolderId: json['parentFolderId'],
      metadataPath: json['metadataPath'],
      contentPath: json['contentPath'],
    );
  }
}
