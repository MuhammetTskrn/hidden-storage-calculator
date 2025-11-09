import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hesap_makinesi/models/vault_item.dart';
import 'package:hesap_makinesi/services/trash_service.dart';
import 'package:hesap_makinesi/models/sort_options.dart';

class VaultService {
  static final VaultService _instance = VaultService._internal();
  factory VaultService() => _instance;
  VaultService._internal();

  static const AUTO_LOCK_DURATION = 60; // 1 minute
  static const TEMPORARY_UNLOCK_DURATION = 30; // 30 seconds
  
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final TrashService _trashService = TrashService();
  late final Directory _vaultDirectory;
  String? _vaultPath;
  bool _isVaultUnlocked = false;
  Timer? _autoLockTimer;
  final Map<String, DateTime> _temporaryUnlockedFolders = {};
  
  TrashService get trashService => _trashService;
  
  bool get isVaultUnlocked => _isVaultUnlocked;
  
  // Add a getter for the vault path
  String? get vaultPath => _vaultPath;

  Future<void> init() async {
    // Initialize the vault directory with a consistent name
    final directory = await getApplicationDocumentsDirectory();
    _vaultDirectory = Directory('${directory.path}/.sysdata_vault');
    
    // Create the directory if it doesn't exist
    if (!await _vaultDirectory.exists()) {
      await _vaultDirectory.create(recursive: true);
    }
    
    _vaultPath = _vaultDirectory.path;
    
    // Initialize trash service
    await _trashService.initialize(_vaultPath!);
    
    // Load vault state
    await _loadVaultState();
    
    // Start auto-lock timer
    _startAutoLockTimer();
  }

  Future<void> _loadVaultState() async {
    final prefs = await SharedPreferences.getInstance();
    _isVaultUnlocked = prefs.getBool('vault_unlocked') ?? false;
  }

  Future<void> _saveVaultState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('vault_unlocked', _isVaultUnlocked);
  }

  void _startAutoLockTimer() {
    _autoLockTimer?.cancel();
    _autoLockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        // Check if we should auto-lock
        // In a real app, you would check for user inactivity
        // For now, we'll just count down from AUTO_LOCK_DURATION
      },
    );
  }

  void resetAutoLockTimer() {
    _startAutoLockTimer();
  }

  Future<void> lockVault() async {
    _isVaultUnlocked = false;
    await _saveVaultState();
    _autoLockTimer?.cancel();
  }

  Future<bool> unlockVault() async {
    _isVaultUnlocked = true;
    await _saveVaultState();
    _startAutoLockTimer();
    return true;
  }

  Future<List<VaultItem>> getVaultItems({SortType sortType = SortType.nameAsc, bool favoritesFirst = true}) async {
    if (!_isVaultUnlocked) return [];
    
    final items = <VaultItem>[];
    try {
      final dir = Directory(_vaultPath!);
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File && entity.path.endsWith('.meta')) {
            try {
              final content = await entity.readAsString();
              final json = jsonDecode(content);
              items.add(VaultItem.fromJson(json));
            } catch (e) {
              // Skip corrupted files
            }
          }
        }
      }
    } catch (e) {
      // Handle error
    }
    
    // Sort items
    _sortItems(items, sortType);
    
    // Move favorites to the top if requested
    if (favoritesFirst) {
      final favorites = items.where((item) => item.isFavorite).toList();
      final nonFavorites = items.where((item) => !item.isFavorite).toList();
      return [...favorites, ...nonFavorites];
    }
    
    return items;
  }
  
  void _sortItems(List<VaultItem> items, SortType sortType) {
    switch (sortType) {
      case SortType.nameAsc:
        items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case SortType.nameDesc:
        items.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
        break;
      case SortType.dateNewest:
        items.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
        break;
      case SortType.dateOldest:
        items.sort((a, b) => a.modifiedAt.compareTo(b.modifiedAt));
        break;
      case SortType.typeFolder:
        items.sort((a, b) {
          if (a.type == b.type) return a.name.compareTo(b.name);
          return a.type == VaultItemType.folder ? -1 : 1;
        });
        break;
      case SortType.typeFile:
        items.sort((a, b) {
          if (a.type == b.type) return a.name.compareTo(b.name);
          return a.type == VaultItemType.note ? -1 : 1;
        });
        break;
      case SortType.sizeSmallest:
      case SortType.sizeLargest:
        // Size sorting requires file size info - implement later if needed
        items.sort((a, b) => a.name.compareTo(b.name));
        break;
    }
  }

  Future<VaultItem?> createFolder(String name) async {
    if (!_isVaultUnlocked) return null;
    
    final id = _generateRandomId();
    final now = DateTime.now();
    final folder = VaultItem(
      id: id,
      name: name,
      createdAt: now,
      modifiedAt: now,
      type: VaultItemType.folder,
    );
    
    // Create folder directory
    final folderDir = Directory('${_vaultPath!}/$id');
    await folderDir.create(recursive: true);
    
    // Save metadata
    await _saveItemMetadata(folder);
    
    return folder;
  }

  Future<VaultItem?> createFolderInFolder(String parentFolderId, String name) async {
    if (!_isVaultUnlocked) return null;
    
    final id = _generateRandomId();
    final now = DateTime.now();
    final folder = VaultItem(
      id: id,
      name: name,
      createdAt: now,
      modifiedAt: now,
      type: VaultItemType.folder,
    );
    
    // Create folder directory inside the parent folder
    final folderDir = Directory('${_vaultPath!}/$parentFolderId/$id');
    await folderDir.create(recursive: true);
    
    // Save metadata in the parent folder directory
    final metaFile = File('${_vaultPath!}/$parentFolderId/$id.meta');
    await metaFile.writeAsString(jsonEncode(folder.toJson()));
    
    return folder;
  }

  Future<VaultItem?> createNote(String name, String content) async {
    if (!_isVaultUnlocked) return null;
    
    final id = _generateRandomId();
    final now = DateTime.now();
    final note = VaultItem(
      id: id,
      name: name,
      createdAt: now,
      modifiedAt: now,
      type: VaultItemType.note,
    );
    
    // Create note file with content
    final noteFile = File('${_vaultPath!}/$id.txt');
    final contentWithHeader = 'Son Düzenleme: ${now.toString()}\n\n$content';
    await noteFile.writeAsString(contentWithHeader);
    
    // Save metadata
    await _saveItemMetadata(note);
    
    return note;
  }

  Future<VaultItem?> createNoteInFolder(String folderId, String name, String content) async {
    if (!_isVaultUnlocked) return null;
    
    final id = _generateRandomId();
    final now = DateTime.now();
    final note = VaultItem(
      id: id,
      name: name,
      createdAt: now,
      modifiedAt: now,
      type: VaultItemType.note,
    );
    
    // Create note file with content in the folder directory
    final noteFile = File('${_vaultPath!}/$folderId/$id.txt');
    final contentWithHeader = 'Son Düzenleme: ${now.toString()}\n\n$content';
    await noteFile.writeAsString(contentWithHeader);
    
    // Save metadata in the folder directory
    final metaFile = File('${_vaultPath!}/$folderId/$id.meta');
    await metaFile.writeAsString(jsonEncode(note.toJson()));
    
    return note;
  }

  Future<void> _saveItemMetadata(VaultItem item) async {
    final metaFile = File('${_vaultPath!}/${item.id}.meta');
    await metaFile.writeAsString(jsonEncode(item.toJson()));
  }

  String _generateRandomId() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = now.toRadixString(36);
    // Ensure we have enough characters
    if (id.length >= 8) {
      return id.substring(0, 8);
    } else {
      // If not enough characters, pad with zeros
      return (id + '00000000').substring(0, 8);
    }
  }

  Future<VaultItem?> renameItem(String id, String newName) async {
    if (!_isVaultUnlocked) return null;
    
    final item = await getItemById(id);
    if (item == null) return null;
    
    if (item.isLocked) return null; // Can't rename locked items
    
    final updatedItem = item.copyWith(
      name: newName,
      modifiedAt: DateTime.now(),
    );
    
    await _saveItemMetadata(updatedItem);
    return updatedItem;
  }

  Future<VaultItem?> getItemById(String id) async {
    if (!_isVaultUnlocked) return null;
    
    try {
      final metaFile = File('${_vaultPath!}/$id.meta');
      if (await metaFile.exists()) {
        final content = await metaFile.readAsString();
        final json = jsonDecode(content);
        return VaultItem.fromJson(json);
      }
    } catch (e) {
      // Handle error
    }
    
    return null;
  }

  Future<String?> getNoteContent(String id) async {
    if (!_isVaultUnlocked) return null;
    
    try {
      // First try to read as a text file
      final noteFile = File('${_vaultPath!}/$id.txt');
      if (await noteFile.exists()) {
        return await noteFile.readAsString();
      }
      
      // If not found, try to read as a binary file
      final binaryFile = File('${_vaultPath!}/$id.dat');
      if (await binaryFile.exists()) {
        // For binary files, we can't return the content directly
        // In a real app, you would handle this differently
        return 'Bu ikili bir dosyadır ve doğrudan görüntülenemez.';
      }
    } catch (e) {
      // Handle error
    }
    
    return null;
  }

  Future<bool> updateNoteContent(String id, String content) async {
    if (!_isVaultUnlocked) return false;
    
    final item = await getItemById(id);
    if (item == null || item.type != VaultItemType.note) return false;
    
    try {
      // Determine which file to update based on extension
      File noteFile;
      if (item.fileExtension != null) {
        // For imported files, use .dat extension
        noteFile = File('${_vaultPath!}/$id.dat');
      } else {
        // For regular notes, use .txt extension
        noteFile = File('${_vaultPath!}/$id.txt');
      }
      
      if (item.fileExtension == null || item.fileExtension == '.txt') {
        // Only update text content for text files
        final contentWithHeader = 'Son Düzenleme: ${DateTime.now().toString()}\n\n$content';
        await noteFile.writeAsString(contentWithHeader);
      }
      
      // Update modified time
      final updatedItem = item.copyWith(modifiedAt: DateTime.now());
      await _saveItemMetadata(updatedItem);
      
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> lockFolder(String id, String pin) async {
    if (!_isVaultUnlocked) return false;
    
    final item = await getItemById(id);
    if (item == null || item.type != VaultItemType.folder) return false;
    
    try {
      final updatedItem = item.copyWith(
        isLocked: true,
        pin: pin,
        modifiedAt: DateTime.now(),
      );
      
      await _saveItemMetadata(updatedItem);
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> unlockFolder(String id, String pin) async {
    if (!_isVaultUnlocked) return false;
    
    final item = await getItemById(id);
    if (item == null || !item.isLocked) return false;
    
    if (item.pin == pin) {
      // Temporarily unlock the folder for 30 seconds
      _temporaryUnlockedFolders[id] = DateTime.now().add(Duration(seconds: TEMPORARY_UNLOCK_DURATION));
      return true;
    }
    
    return false;
  }
  
  void temporaryUnlockWithBiometric(String id) {
    // Unlock folder with biometric authentication - bypass PIN check
    _temporaryUnlockedFolders[id] = DateTime.now().add(Duration(seconds: TEMPORARY_UNLOCK_DURATION));
  }
  
  bool isFolderTemporarilyUnlocked(String folderId) {
    final unlockTime = _temporaryUnlockedFolders[folderId];
    if (unlockTime == null) return false;
    
    // Check if the temporary unlock period has expired
    if (DateTime.now().isAfter(unlockTime)) {
      _temporaryUnlockedFolders.remove(folderId);
      return false;
    }
    
    return true;
  }
  
  void _cleanupExpiredTemporaryUnlocks() {
    final now = DateTime.now();
    _temporaryUnlockedFolders.removeWhere((id, unlockTime) => now.isAfter(unlockTime));
  }
  
  Future<bool> deleteItem(String id) async {
    if (!_isVaultUnlocked) return false;
    
    try {
      final item = await getItemById(id);
      if (item == null) return false;
      
      // Delete metadata file
      final metaFile = File('${_vaultPath!}/$id.meta');
      if (await metaFile.exists()) {
        await metaFile.delete();
      }
      
      // Delete content (folder or note)
      if (item.type == VaultItemType.folder) {
        final folderDir = Directory('${_vaultPath!}/$id');
        if (await folderDir.exists()) {
          await folderDir.delete(recursive: true);
        }
      } else {
        // For notes, try both .txt and .dat extensions
        final noteFileTxt = File('${_vaultPath!}/$id.txt');
        if (await noteFileTxt.exists()) {
          await noteFileTxt.delete();
        }
        
        final noteFileDat = File('${_vaultPath!}/$id.dat');
        if (await noteFileDat.exists()) {
          await noteFileDat.delete();
        }
      }
      
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> deleteItemInFolder(String folderId, String id) async {
    if (!_isVaultUnlocked) return false;
    
    try {
      // Delete metadata file in folder
      final metaFile = File('${_vaultPath!}/$folderId/$id.meta');
      if (await metaFile.exists()) {
        await metaFile.delete();
      }
      
      // Delete content file in folder (try both .txt and .dat)
      final noteFileTxt = File('${_vaultPath!}/$folderId/$id.txt');
      if (await noteFileTxt.exists()) {
        await noteFileTxt.delete();
      }
      
      final noteFileDat = File('${_vaultPath!}/$folderId/$id.dat');
      if (await noteFileDat.exists()) {
        await noteFileDat.delete();
      }
      
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<List<VaultItem>> getFolderContents(String folderId, {SortType sortType = SortType.nameAsc, bool favoritesFirst = true}) async {
    if (!_isVaultUnlocked) return [];
    
    final items = <VaultItem>[];
    try {
      final folderDir = Directory('${_vaultPath!}/$folderId');
      if (await folderDir.exists()) {
        await for (final entity in folderDir.list()) {
          if (entity is File && entity.path.endsWith('.meta')) {
            try {
              final content = await entity.readAsString();
              final json = jsonDecode(content);
              items.add(VaultItem.fromJson(json));
            } catch (e) {
              // Skip corrupted files
            }
          }
        }
      }
    } catch (e) {
      // Handle error
    }
    
    // Sort items
    _sortItems(items, sortType);
    
    // Move favorites to the top if requested
    if (favoritesFirst) {
      final favorites = items.where((item) => item.isFavorite).toList();
      final nonFavorites = items.where((item) => !item.isFavorite).toList();
      return [...favorites, ...nonFavorites];
    }
    
    return items;
  }
  
  // Change folder color
  Future<bool> changeFolderColor(String itemId, String color, {String? parentFolderId}) async {
    if (!_isVaultUnlocked) return false;
    
    try {
      String metaPath;
      if (parentFolderId != null) {
        metaPath = '${_vaultPath!}/$parentFolderId/$itemId.meta';
      } else {
        metaPath = '${_vaultPath!}/$itemId.meta';
      }
      
      final metaFile = File(metaPath);
      if (!await metaFile.exists()) return false;
      
      final content = await metaFile.readAsString();
      final item = VaultItem.fromJson(jsonDecode(content));
      
      final updatedItem = item.copyWith(
        color: color,
        modifiedAt: DateTime.now(),
      );
      
      await metaFile.writeAsString(jsonEncode(updatedItem.toJson()));
      return true;
    } catch (e) {
      print('Error changing color: $e');
      return false;
    }
  }
  
  // Update notes and tags
  Future<bool> updateNotesAndTags(String itemId, String notes, List<String> tags, {String? parentFolderId}) async {
    if (!_isVaultUnlocked) return false;
    
    try {
      String metaPath;
      if (parentFolderId != null) {
        metaPath = '${_vaultPath!}/$parentFolderId/$itemId.meta';
      } else {
        metaPath = '${_vaultPath!}/$itemId.meta';
      }
      
      final metaFile = File(metaPath);
      if (!await metaFile.exists()) return false;
      
      final content = await metaFile.readAsString();
      final item = VaultItem.fromJson(jsonDecode(content));
      
      final updatedItem = item.copyWith(
        notes: notes.isEmpty ? null : notes,
        tags: tags,
        modifiedAt: DateTime.now(),
      );
      
      await metaFile.writeAsString(jsonEncode(updatedItem.toJson()));
      return true;
    } catch (e) {
      print('Error updating notes and tags: $e');
      return false;
    }
  }
  
  // Toggle favorite status
  Future<bool> toggleFavorite(String itemId, {String? parentFolderId}) async {
    if (!_isVaultUnlocked) return false;
    
    try {
      // Read metadata from correct location
      String metaPath;
      if (parentFolderId != null) {
        metaPath = '${_vaultPath!}/$parentFolderId/$itemId.meta';
      } else {
        metaPath = '${_vaultPath!}/$itemId.meta';
      }
      
      final metaFile = File(metaPath);
      if (!await metaFile.exists()) {
        print('Metadata file not found: $metaPath');
        return false;
      }
      
      final content = await metaFile.readAsString();
      final item = VaultItem.fromJson(jsonDecode(content));
      
      final updatedItem = item.copyWith(
        isFavorite: !item.isFavorite,
        modifiedAt: DateTime.now(),
      );
      
      // Save metadata
      await metaFile.writeAsString(jsonEncode(updatedItem.toJson()));
      
      print('Toggled favorite for ${item.name}: ${updatedItem.isFavorite}');
      return true;
    } catch (e) {
      print('Error toggling favorite: $e');
      return false;
    }
  }

  Future<void> dispose() async {
    _autoLockTimer?.cancel();
  }
}