import 'package:flutter_test/flutter_test.dart';
import 'package:stitch_main_calculator/models/vault_item.dart';

void main() {
  group('VaultItem', () {
    test('should create vault item correctly', () {
      final now = DateTime.now();
      final item = VaultItem(
        id: 'test123',
        name: 'Test Folder',
        createdAt: now,
        modifiedAt: now,
        type: VaultItemType.folder,
      );

      expect(item.id, 'test123');
      expect(item.name, 'Test Folder');
      expect(item.type, VaultItemType.folder);
    });

    test('should convert to and from JSON', () {
      final now = DateTime.now();
      final item = VaultItem(
        id: 'test123',
        name: 'Test Folder',
        createdAt: now,
        modifiedAt: now,
        type: VaultItemType.folder,
      );

      final json = item.toJson();
      final itemFromJson = VaultItem.fromJson(json);

      expect(itemFromJson.id, item.id);
      expect(itemFromJson.name, item.name);
      expect(itemFromJson.type, item.type);
    });

    test('should copy with new values', () {
      final now = DateTime.now();
      final item = VaultItem(
        id: 'test123',
        name: 'Test Folder',
        createdAt: now,
        modifiedAt: now,
        type: VaultItemType.folder,
      );

      final copiedItem = item.copyWith(name: 'New Name');
      expect(copiedItem.name, 'New Name');
      expect(copiedItem.id, item.id);
    });
  });
}