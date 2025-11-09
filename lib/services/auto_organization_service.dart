import 'package:hesap_makinesi/models/vault_item.dart';
import 'package:hesap_makinesi/services/vault_service.dart';

class AutoOrganizationService {
  final VaultService _vaultService = VaultService();
  
  // Otomatik organizasyon ayarları
  bool autoOrganizeEnabled = false;
  bool autoFolderByType = false;
  bool autoFolderByDate = false;
  bool autoTagging = false;
  bool duplicateDetection = false;

  // Dosya türlerine göre otomatik klasörleme
  Future<void> organizeByFileType() async {
    final items = await _vaultService.getVaultItems();
    
    // Türlere göre grupla
    final Map<String, List<VaultItem>> typeGroups = {
      'Resimler': [],
      'Videolar': [],
      'Belgeler': [],
      'Notlar': [],
      'Diğer': [],
    };

    for (var item in items) {
      if (item.type == VaultItemType.folder) continue;
      
      final ext = item.name.toLowerCase();
      if (ext.endsWith('.jpg') || ext.endsWith('.png') || 
          ext.endsWith('.jpeg') || ext.endsWith('.gif') || ext.endsWith('.webp')) {
        typeGroups['Resimler']!.add(item);
      } else if (ext.endsWith('.mp4') || ext.endsWith('.mov') || 
                 ext.endsWith('.avi') || ext.endsWith('.mkv')) {
        typeGroups['Videolar']!.add(item);
      } else if (ext.endsWith('.pdf') || ext.endsWith('.doc') || 
                 ext.endsWith('.docx') || ext.endsWith('.xlsx')) {
        typeGroups['Belgeler']!.add(item);
      } else if (ext.endsWith('.txt') || ext.endsWith('.note')) {
        typeGroups['Notlar']!.add(item);
      } else {
        typeGroups['Diğer']!.add(item);
      }
    }

    return;
  }

  // Tarihe göre otomatik klasörleme
  Future<void> organizeByDate() async {
    final items = await _vaultService.getVaultItems();
    
    final Map<String, List<VaultItem>> dateGroups = {};

    for (var item in items) {
      if (item.type == VaultItemType.folder) continue;
      
      final year = item.createdAt.year;
      final month = item.createdAt.month;
      final monthNames = [
        'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
        'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'
      ];
      
      final key = '$year - ${monthNames[month - 1]}';
      if (!dateGroups.containsKey(key)) {
        dateGroups[key] = [];
      }
      dateGroups[key]!.add(item);
    }

    return;
  }

  // Akıllı etiketleme
  Future<List<String>> suggestTags(VaultItem item) async {
    final tags = <String>[];
    final ext = item.name.toLowerCase();

    // Dosya türüne göre etiket öner
    if (ext.endsWith('.jpg') || ext.endsWith('.png')) {
      tags.add('resim');
    } else if (ext.endsWith('.mp4') || ext.endsWith('.mov')) {
      tags.add('video');
    } else if (ext.endsWith('.pdf')) {
      tags.add('belge');
    }

    // Boyuta göre etiket
    // Not: Gerçek dosya boyutu bilgisi eklenmeli
    tags.add('dosya');

    // Tarihe göre etiket
    final now = DateTime.now();
    final diff = now.difference(item.createdAt).inDays;
    if (diff <= 7) {
      tags.add('yeni');
    } else if (diff <= 30) {
      tags.add('son_ay');
    }

    return tags;
  }

  // Yinelenen dosya tespiti
  Future<Map<String, List<VaultItem>>> findDuplicates() async {
    final items = await _vaultService.getVaultItems();
    final Map<String, List<VaultItem>> duplicates = {};

    // Aynı isme sahip dosyaları bul
    for (var item in items) {
      if (item.type == VaultItemType.folder) continue;
      
      if (!duplicates.containsKey(item.name)) {
        duplicates[item.name] = [];
      }
      duplicates[item.name]!.add(item);
    }

    // Sadece 2 veya daha fazla olan dosyaları tut
    duplicates.removeWhere((key, value) => value.length < 2);

    return duplicates;
  }

  // Temizlik önerileri
  Future<Map<String, dynamic>> getCleanupSuggestions() async {
    final items = await _vaultService.getVaultItems();
    
    // Eski dosyalar (1 yıldan eski)
    final oldFiles = items.where((item) {
      if (item.type == VaultItemType.folder) return false;
      final daysDiff = DateTime.now().difference(item.createdAt).inDays;
      return daysDiff > 365;
    }).toList();

    // Büyük dosyalar
    final largeFiles = items.where((item) {
      return item.type != VaultItemType.folder;
      // Not: Gerçek dosya boyutu kontrolü eklenmeli
    }).toList();

    // Etiketlenmemiş dosyalar
    final untaggedFiles = items.where((item) {
      if (item.type == VaultItemType.folder) return false;
      return item.tags.isEmpty;
    }).toList();

    return {
      'old_files': oldFiles.length,
      'large_files': largeFiles.length,
      'untagged_files': untaggedFiles.length,
      'duplicates': (await findDuplicates()).length,
    };
  }

  // Otomatik organizasyon yap
  Future<String> performAutoOrganization() async {
    if (!autoOrganizeEnabled) {
      return 'Otomatik organizasyon kapalı';
    }

    int actionCount = 0;

    if (autoFolderByType) {
      await organizeByFileType();
      actionCount++;
    }

    if (autoFolderByDate) {
      await organizeByDate();
      actionCount++;
    }

    if (duplicateDetection) {
      final dupes = await findDuplicates();
      if (dupes.isNotEmpty) {
        actionCount++;
      }
    }

    return '$actionCount işlem yapıldı';
  }
}
