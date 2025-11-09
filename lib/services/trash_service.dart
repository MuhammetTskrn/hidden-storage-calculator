import 'dart:io';
import 'dart:convert';
import 'dart:async';
import '../models/trash_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TrashService {
  static const String TRASH_FOLDER_NAME = '.trash';
  static const int DAYS_BEFORE_PERMANENT_DELETE = 10;
  static const String PREF_USE_TRASH = 'use_trash';
  
  String? _vaultPath;
  Timer? _cleanupTimer;
  bool _useTrash = true; // Varsayılan olarak aktif
  
  Future<void> initialize(String vaultPath) async {
    _vaultPath = vaultPath;
    
    // Çöp kutusu klasörünü oluştur
    final trashDir = Directory('$_vaultPath/$TRASH_FOLDER_NAME');
    if (!await trashDir.exists()) {
      await trashDir.create(recursive: true);
    }
    
    // Kullanıcı tercihinialım
    final prefs = await SharedPreferences.getInstance();
    _useTrash = prefs.getBool(PREF_USE_TRASH) ?? true;
    
    // Otomatik temizleme timer'ını başlat (günde bir kez)
    _cleanupTimer = Timer.periodic(const Duration(hours: 24), (_) {
      _cleanupExpiredItems();
    });
    
    // İlk başlangıçta da temizle
    _cleanupExpiredItems();
  }
  
  bool get useTrash => _useTrash;
  
  Future<void> setUseTrash(bool value) async {
    _useTrash = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PREF_USE_TRASH, value);
  }
  
  Future<bool> moveToTrash({
    required String itemId,
    required String name,
    required String metadataPath,
    required String contentPath,
    String? parentFolderId,
  }) async {
    if (_vaultPath == null) return false;
    
    try {
      final trashId = _generateTrashId();
      final now = DateTime.now();
      final permanentDeleteAt = now.add(Duration(days: DAYS_BEFORE_PERMANENT_DELETE));
      
      final trashItem = TrashItem(
        id: trashId,
        originalItemId: itemId,
        name: name,
        deletedAt: now,
        permanentDeleteAt: permanentDeleteAt,
        parentFolderId: parentFolderId,
        metadataPath: metadataPath,
        contentPath: contentPath,
      );
      
      // Çöp kutusu klasörüne taşı
      final trashItemDir = Directory('$_vaultPath/$TRASH_FOLDER_NAME/$trashId');
      await trashItemDir.create(recursive: true);
      
      // Metadata ve content dosyalarını taşı
      final metaFile = File(metadataPath);
      if (await metaFile.exists()) {
        await metaFile.copy('$_vaultPath/$TRASH_FOLDER_NAME/$trashId/original.meta');
        await metaFile.delete();
      }
      
      // Content dosyasını taşı (eğer dosya ise)
      final contentFile = File(contentPath);
      if (await contentFile.exists()) {
        final extension = contentPath.split('.').last;
        await contentFile.copy('$_vaultPath/$TRASH_FOLDER_NAME/$trashId/content.$extension');
        await contentFile.delete();
      } else {
        // Klasör ise tüm içeriği taşı
        final contentDir = Directory(contentPath);
        if (await contentDir.exists()) {
          await _moveDirectory(contentDir.path, '$_vaultPath/$TRASH_FOLDER_NAME/$trashId/content');
          await contentDir.delete(recursive: true);
        }
      }
      
      // Çöp kutusu metadata'sını kaydet
      final trashMetaFile = File('$_vaultPath/$TRASH_FOLDER_NAME/$trashId/trash.meta');
      await trashMetaFile.writeAsString(jsonEncode(trashItem.toJson()));
      
      return true;
    } catch (e) {
      print('Error moving to trash: $e');
      return false;
    }
  }
  
  Future<List<TrashItem>> getTrashItems() async {
    if (_vaultPath == null) return [];
    
    final items = <TrashItem>[];
    try {
      final trashDir = Directory('$_vaultPath/$TRASH_FOLDER_NAME');
      if (await trashDir.exists()) {
        await for (final entity in trashDir.list()) {
          if (entity is Directory) {
            final metaFile = File('${entity.path}/trash.meta');
            if (await metaFile.exists()) {
              try {
                final content = await metaFile.readAsString();
                final json = jsonDecode(content);
                items.add(TrashItem.fromJson(json));
              } catch (e) {
                print('Error reading trash item: $e');
              }
            }
          }
        }
      }
    } catch (e) {
      print('Error getting trash items: $e');
    }
    
    // Silinecek tarihe göre sırala (en yakın önce)
    items.sort((a, b) => a.permanentDeleteAt.compareTo(b.permanentDeleteAt));
    return items;
  }
  
  Future<bool> restoreItem(String trashId) async {
    if (_vaultPath == null) return false;
    
    try {
      // Trash metadata'sını oku
      final trashMetaFile = File('$_vaultPath/$TRASH_FOLDER_NAME/$trashId/trash.meta');
      if (!await trashMetaFile.exists()) return false;
      
      final content = await trashMetaFile.readAsString();
      final trashItem = TrashItem.fromJson(jsonDecode(content));
      
      // Orijinal konuma geri getir
      final originalMetaFile = File('$_vaultPath/$TRASH_FOLDER_NAME/$trashId/original.meta');
      if (await originalMetaFile.exists()) {
        await originalMetaFile.copy(trashItem.metadataPath);
      }
      
      // Content'i geri getir
      final trashContentPath = '$_vaultPath/$TRASH_FOLDER_NAME/$trashId/content';
      final contentDir = Directory(trashContentPath);
      if (await contentDir.exists()) {
        // Klasör ise
        await _moveDirectory(trashContentPath, trashItem.contentPath);
      } else {
        // Dosya ise - uzantıyı bul
        final trashItemDir = Directory('$_vaultPath/$TRASH_FOLDER_NAME/$trashId');
        await for (final entity in trashItemDir.list()) {
          if (entity.path.contains('content.')) {
            await File(entity.path).copy(trashItem.contentPath);
            break;
          }
        }
      }
      
      // Çöp kutusundan sil
      await Directory('$_vaultPath/$TRASH_FOLDER_NAME/$trashId').delete(recursive: true);
      
      return true;
    } catch (e) {
      print('Error restoring item: $e');
      return false;
    }
  }
  
  Future<bool> permanentlyDelete(String trashId) async {
    if (_vaultPath == null) return false;
    
    try {
      final trashItemDir = Directory('$_vaultPath/$TRASH_FOLDER_NAME/$trashId');
      if (await trashItemDir.exists()) {
        await trashItemDir.delete(recursive: true);
        return true;
      }
      return false;
    } catch (e) {
      print('Error permanently deleting: $e');
      return false;
    }
  }
  
  Future<void> _cleanupExpiredItems() async {
    final items = await getTrashItems();
    final now = DateTime.now();
    
    for (final item in items) {
      if (now.isAfter(item.permanentDeleteAt)) {
        await permanentlyDelete(item.id);
        print('Auto-deleted expired item: ${item.name}');
      }
    }
  }
  
  Future<void> _moveDirectory(String source, String destination) async {
    final sourceDir = Directory(source);
    final destDir = Directory(destination);
    
    if (!await destDir.exists()) {
      await destDir.create(recursive: true);
    }
    
    await for (final entity in sourceDir.list(recursive: true)) {
      final relativePath = entity.path.substring(source.length);
      final newPath = destination + relativePath;
      
      if (entity is File) {
        await entity.copy(newPath);
      } else if (entity is Directory) {
        await Directory(newPath).create(recursive: true);
      }
    }
  }
  
  String _generateTrashId() {
    return DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  }
  
  Future<int> getTrashSize() async {
    if (_vaultPath == null) return 0;
    
    int totalSize = 0;
    try {
      final trashDir = Directory('$_vaultPath/$TRASH_FOLDER_NAME');
      if (await trashDir.exists()) {
        await for (final entity in trashDir.list(recursive: true)) {
          if (entity is File) {
            totalSize += await entity.length();
          }
        }
      }
    } catch (e) {
      print('Error calculating trash size: $e');
    }
    
    return totalSize;
  }
  
  Future<void> emptyTrash() async {
    final items = await getTrashItems();
    for (final item in items) {
      await permanentlyDelete(item.id);
    }
  }
  
  void dispose() {
    _cleanupTimer?.cancel();
  }
}
