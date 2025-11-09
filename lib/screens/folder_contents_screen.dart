import 'package:flutter/material.dart';
import 'package:hesap_makinesi/models/vault_item.dart';
import 'package:hesap_makinesi/services/vault_service.dart';
import 'package:hesap_makinesi/widgets/context_menu_sheet.dart' as custom;
import 'package:hesap_makinesi/screens/note_editor_screen.dart';
import 'package:hesap_makinesi/models/sort_options.dart';
import 'dart:io';
import 'dart:convert';
import 'package:local_auth/local_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hesap_makinesi/utils/media_file_utils.dart';

class FolderContentsScreen extends StatefulWidget {
  final String folderId;
  
  const FolderContentsScreen({super.key, required this.folderId});

  @override
  State<FolderContentsScreen> createState() => _FolderContentsScreenState();
}

class _FolderContentsScreenState extends State<FolderContentsScreen> {
  final VaultService _vaultService = VaultService();
  List<VaultItem> _items = [];
  bool _isLoading = true;
  VaultItem? _folder;
  SortType _currentSort = SortType.nameAsc;
  bool _showFavoritesFirst = true;
  bool _isSelectionMode = false;
  Set<String> _selectedItems = {};

  @override
  void initState() {
    super.initState();
    _loadFolderInfo();
    _loadItems();
  }

  Future<void> _loadFolderInfo() async {
    final folder = await _vaultService.getItemById(widget.folderId);
    if (folder != null) {
      setState(() {
        _folder = folder;
      });
    }
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      final items = await _vaultService.getFolderContents(
        widget.folderId,
        sortType: _currentSort,
        favoritesFirst: _showFavoritesFirst,
      );
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

void _showPinInputDialog(VaultItem item) {
  final LocalAuthentication auth = LocalAuthentication();
  TextEditingController pinController = TextEditingController();
  final itemType = item.type == VaultItemType.folder ? 'Klasör' : 'Dosya';
  
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        title: Text('${itemType}ü Kilitle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('4 Haneli PIN Girin'),
            const SizedBox(height: 16),
            TextField(
              controller: pinController,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(hintText: 'PIN'),
            ),
            const SizedBox(height: 16),
            // Add biometric option
            FutureBuilder<bool>(
              future: auth.canCheckBiometrics,
              builder: (context, snapshot) {
                if (snapshot.data == true) {
                  return ElevatedButton.icon(
                    onPressed: () async {
                      try {
                        final bool didAuthenticate = await auth.authenticate(
                          localizedReason: '${itemType}ü kilitlemek için kimliğinizi doğrulayın',
                          options: const AuthenticationOptions(
                            biometricOnly: true,
                          ),
                        );
                        
                        if (didAuthenticate) {
                          // Use a default PIN for biometric authentication
                          final result = await _vaultService.lockFolder(item.id, '1234');
                          if (result) {
                            Navigator.pop(context);
                            _loadItems();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$itemType biyometrik kimlik doğrulama ile kilitlendi')),
                            );
                          }
                        }
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Biyometrik kimlik doğrulama başarısız oldu')),
                        );
                      }
                    },
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Biyometrik Kimlik Doğrulama ile Kilitle'),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () async {
              if (pinController.text.length == 4) {
                final result = await _vaultService.lockFolder(item.id, pinController.text);
                if (result) {
                  Navigator.pop(context);
                  _loadItems();
                }
            }
            },
            child: const Text('Kilitle'),
          ),
        ],
      );
    },
  );
}

  void _showContextMenu(VaultItem item) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return custom.ContextMenuSheet(
          item: item,
          onActionSelected: (action) async {
            Navigator.pop(context); // Close the bottom sheet
            
            switch (action) {
  case custom.ContextAction.rename:
    // Implement rename functionality
    _renameItem(item);
    break;

  case custom.ContextAction.delete:
    if (!item.isLocked || _vaultService.isFolderTemporarilyUnlocked(item.id)) {
      // Show confirmation dialog before deleting
      final deleteResult = await _showDeleteConfirmationDialog(item.name);
      if (deleteResult != null && deleteResult['confirmed'] == true) {
        final useTrash = deleteResult['useTrash'] ?? false;
        bool success = false;
        
        if (useTrash) {
          // Çöp kutusuna taşı
          final metadataPath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.meta';
          String contentPath;
          
          if (item.fileExtension != null) {
            contentPath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.dat';
          } else {
            contentPath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.txt';
          }
          
          success = await _vaultService.trashService.moveToTrash(
            itemId: item.id,
            name: item.name,
            metadataPath: metadataPath,
            contentPath: contentPath,
            parentFolderId: widget.folderId,
          );
          
          if (success && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Öğe çöp kutusuna taşındı (10 gün sonra silinecek)'),
                duration: Duration(seconds: 3),
              ),
            );
          }
        } else {
          // Kalıcı olarak sil
          success = await _vaultService.deleteItemInFolder(widget.folderId, item.id);
          
          if (success && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Öğe kalıcı olarak silindi')),
            );
          }
        }
        
        if (success) {
          _loadItems();
        } else if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Öğe silinirken hata oluştu')),
          );
        }
      }
    } else {
      // Check if context is still mounted before showing snackbar
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kilitli öğeler silinemez')),
        );
      }
    }
    break;

  case custom.ContextAction.lock:
    // Show PIN input dialog for both folders and files
    _showPinInputDialog(item);
    break;

  case custom.ContextAction.unlock:
    // Show unlock dialog for both folders and files
    _showUnlockFolderDialog(item);
    break;

  case custom.ContextAction.share:
    // Implement share functionality
    _shareItem(item);
    break;
    
  case custom.ContextAction.openWith:
    // Implement open with functionality
    _openFileWithChooser(item);
    break;
    
  case custom.ContextAction.details:
    // Show details dialog
    _showItemDetails(item);
    break;
    
  case custom.ContextAction.favorite:
    // Toggle favorite
    final success = await _vaultService.toggleFavorite(item.id, parentFolderId: widget.folderId);
    if (success) {
      _loadItems();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(item.isFavorite ? 'Favorilerden çıkarıldı' : 'Favorilere eklendi'),
          ),
        );
      }
    }
    break;
    
  case custom.ContextAction.color:
    // Renk değiştirme sadece klasörler için
    break;
    
  case custom.ContextAction.move:
    // Taşı/Kopyala
    break;
    
  case custom.ContextAction.notes:
    // Not ve etiketler
    break;
}
          },
        );
      },
    );
  }

  void _shareItem(VaultItem item) async {
    try {
      // Get the file path
      String filePath;
      if (item.type == VaultItemType.folder) {
        // For folders, we can't share directly, show a message
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Klasörler paylaşılamaz')),
          );
        }
        return;
      } else if (item.fileExtension != null) {
        // For imported files
        filePath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.dat';
      } else {
        // For regular notes
        filePath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.txt';
      }
      
      final file = File(filePath);
      if (await file.exists()) {
        // Share the file using share_plus
        final result = await Share.shareXFiles(
          [XFile(filePath)],
          text: 'Paylaşılan dosya: ${item.name}',
        );
        
        if (context.mounted && result.status == ShareResultStatus.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Dosya başarıyla paylaşıldı')),
          );
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Paylaşılacak dosya bulunamadı')),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Paylaşım sırasında hata oluştu: $e')),
        );
      }
    }
  }

  /// Shows a confirmation dialog before deleting an item
  /// Returns a Map with 'confirmed' (bool) and 'useTrash' (bool)
  Future<Map<String, bool>?> _showDeleteConfirmationDialog(String itemName) async {
    bool useTrash = _vaultService.trashService.useTrash; // Kullanıcının tercihini al
    
    final result = await showDialog<Map<String, bool>>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Öğeyi Sil'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$itemName öğesini silmek istediğinize emin misiniz?'),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Checkbox(
                        value: useTrash,
                        onChanged: (value) {
                          setState(() {
                            useTrash = value ?? true;
                          });
                        },
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              useTrash = !useTrash;
                            });
                          },
                          child: const Text(
                            'Çöp kutusuna taşı\n(10 gün sonra otomatik silinir)',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, null),
                  child: const Text('İptal'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, {'confirmed': true, 'useTrash': useTrash}),
                  child: Text(useTrash ? 'Çöp Kutusuna Taşı' : 'Kalıcı Sil'),
                  style: TextButton.styleFrom(
                    foregroundColor: useTrash ? Colors.orange : Colors.red,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    
    return result;
  }

  Future<void> _renameItem(VaultItem item) async {
    final TextEditingController nameController = TextEditingController(text: item.name);
    final result = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Yeniden Adlandır'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(hintText: 'Yeni Ad'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, nameController.text),
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );
    
    if (result != null && result.isNotEmpty && result != item.name) {
      final updatedItem = await _vaultService.renameItem(item.id, result);
      if (updatedItem != null) {
        _loadItems();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Scaffold(
      appBar: AppBar(
        leading: _isSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  setState(() {
                    _isSelectionMode = false;
                    _selectedItems.clear();
                  });
                },
              )
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(context),
              ),
        title: _isSelectionMode
            ? Text('${_selectedItems.length} seçili')
            : Text(_folder?.name ?? 'Klasör'),
        centerTitle: true,
        actions: _isSelectionMode
            ? [
                IconButton(
                  icon: const Icon(Icons.select_all),
                  onPressed: () {
                    setState(() {
                      if (_selectedItems.length == _items.length) {
                        _selectedItems.clear();
                      } else {
                        _selectedItems = _items.map((e) => e.id).toSet();
                      }
                    });
                  },
                  tooltip: 'Tümünü Seç',
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  tooltip: 'Toplu İşlemler',
                  enabled: _selectedItems.isNotEmpty,
                  onSelected: (value) {
                    switch (value) {
                      case 'delete':
                        _bulkDelete();
                        break;
                      case 'move':
                        _bulkMove();
                        break;
                      case 'favorite':
                        _bulkFavorite();
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, color: Colors.red),
                          SizedBox(width: 12),
                          Text('Toplu Sil'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'favorite',
                      child: Row(
                        children: [
                          Icon(Icons.star, color: Color(0xFFFFD700)),
                          SizedBox(width: 12),
                          Text('Favorilere Ekle'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'move',
                      child: Row(
                        children: [
                          Icon(Icons.drive_file_move, color: Colors.blue),
                          SizedBox(width: 12),
                          Text('Toplu Taşı'),
                        ],
                      ),
                    ),
                  ],
                ),
              ]
            : [
          PopupMenuButton<SortType>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sırala',
            onSelected: (SortType value) {
              setState(() {
                _currentSort = value;
              });
              _loadItems();
            },
            itemBuilder: (context) => SortType.values.map((sortType) {
              return PopupMenuItem<SortType>(
                value: sortType,
                child: Row(
                  children: [
                    Text(sortType.icon),
                    const SizedBox(width: 8),
                    Text(sortType.displayName),
                    if (_currentSort == sortType) ...[
                      const Spacer(),
                      const Icon(Icons.check, color: Colors.green, size: 20),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Diğer Seçenekler',
            onSelected: (value) {
              if (value == 'select_mode') {
                setState(() {
                  _isSelectionMode = true;
                });
              } else if (value == 'folder_options' && _folder != null) {
                _showFolderContextMenu(_folder!);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'select_mode',
                child: Row(
                  children: [
                    Icon(Icons.checklist, color: Color(0xFF13B9A5)),
                    SizedBox(width: 12),
                    Text('Çoklu Seç'),
                  ],
                ),
              ),
              if (_folder != null)
                const PopupMenuItem(
                  value: 'folder_options',
                  child: Row(
                    children: [
                      Icon(Icons.folder_open, color: Color(0xFF13B9A5)),
                      SizedBox(width: 12),
                      Text('Klasör Ayarları'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return _buildItemTile(item);
                  },
                ),
      floatingActionButton: FloatingActionButton(
        heroTag: "btn3",
        onPressed: _showAddOptions,
        backgroundColor: const Color(0xFF13B9A5),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  void _showAddOptions() {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF2C2C2C),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              Container(
                height: 5,
                width: 36,
                margin: const EdgeInsets.only(top: 12, bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              
              // Title
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Text(
                  'Yeni Öğe Ekle',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              
              // Menu items
              Column(
                children: [
                  _buildAddMenuItem(
                    context,
                    icon: Icons.note_add,
                    label: 'Yeni Not',
                    iconColor: const Color(0xFF50E3C2),
                    onTap: () {
                      Navigator.pop(context);
                      _createNoteInFolder();
                    },
                  ),
                  _buildAddMenuItem(
                    context,
                    icon: Icons.create_new_folder,
                    label: 'Yeni Klasör',
                    iconColor: const Color(0xFF50E3C2),
                    onTap: () {
                      Navigator.pop(context);
                      _createFolderInFolder();
                    },
                  ),
                  _buildAddMenuItem(
                    context,
                    icon: Icons.file_upload,
                    label: 'Dosya Aktar',
                    iconColor: const Color(0xFF50E3C2),
                    onTap: () {
                      Navigator.pop(context);
                      _importFile();
                    },
                  ),
                ],
              ),
              
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAddMenuItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 16),
            Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _createFolderInFolder() {
    final TextEditingController nameController = TextEditingController();
    showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Yeni Klasör'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(hintText: 'Klasör Adı'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context, nameController.text);
              },
              child: const Text('Oluştur'),
            ),
          ],
        );
      },
    ).then((result) async {
      if (result != null && result.isNotEmpty) {
        // Create folder in the current folder using the service
        final folder = await _vaultService.createFolderInFolder(widget.folderId, result);
        if (folder != null) {
          _loadItems();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Klasör oluşturulurken hata oluştu')),
          );
        }
      }
    });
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

  void _importFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        withData: false, // DON'T load into memory - use file path instead
      );
      
      if (result != null && result.files.single.path != null) {
        final file = result.files.single;
        final fileName = file.name;
        final filePath = file.path!;
        final sourceFile = File(filePath);
        
        // Check file size
        final fileSize = await sourceFile.length();
        final fileSizeInMB = fileSize / (1024 * 1024);
        
        print('Importing file: $fileName');
        print('File size: ${fileSizeInMB.toStringAsFixed(2)} MB');
        
        // Show warning for very large files (>500 MB)
        if (fileSizeInMB > 500 && context.mounted) {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Büyük Dosya'),
              content: Text(
                'Bu dosya ${fileSizeInMB.toStringAsFixed(0)} MB boyutunda.\n\n'
                'Yükleme işlemi biraz zaman alabilir. Devam etmek istiyor musunuz?'
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('İptal'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Devam'),
                ),
              ],
            ),
          );
          
          if (confirm != true) return;
        }
        
        // Show loading indicator for large files
        if (context.mounted && fileSizeInMB > 50) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => WillPopScope(
              onWillPop: () async => false,
              child: const AlertDialog(
                content: Row(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(width: 20),
                    Expanded(child: Text('Dosya kopyalanıyor...\nLütfen bekleyin.')),
                  ],
                ),
              ),
            ),
          );
        }
        
        try {
          // Determine file extension
          final fileExtension = fileName.contains('.') 
              ? fileName.substring(fileName.lastIndexOf('.')).toLowerCase() 
              : null;
          
          // Create a vault item for the imported file
          final id = _generateRandomId();
          final now = DateTime.now();
          final importedFile = VaultItem(
            id: id,
            name: fileName,
            createdAt: now,
            modifiedAt: now,
            type: VaultItemType.note,
            fileExtension: fileExtension,
          );
          
          // Copy file using stream (memory efficient for large files)
          final destinationPath = '${_vaultService.vaultPath}/${widget.folderId}/$id.dat';
          final destinationFile = File(destinationPath);
          
          // Use copy for better performance
          await sourceFile.copy(destinationPath);
          
          print('File copied successfully to: $destinationPath');
          
          // Save metadata
          final metaFile = File('${_vaultService.vaultPath}/${widget.folderId}/$id.meta');
          await metaFile.writeAsString(jsonEncode(importedFile.toJson()));
          
          // Close loading dialog if shown
          if (context.mounted && fileSizeInMB > 50) {
            Navigator.pop(context);
          }
          
          _loadItems();
          
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$fileName içe aktarıldı (${fileSizeInMB.toStringAsFixed(1)} MB)')),
            );
          }
        } catch (e) {
          print('Error during file import: $e');
          // Close loading dialog if shown
          if (context.mounted && fileSizeInMB > 50) {
            Navigator.pop(context);
          }
          rethrow;
        }
      }
    } catch (e) {
      print('File import failed: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dosya aktarımı başarısız oldu: $e')),
        );
      }
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.folder_off,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 20),
          const Text(
            'Bu klasör boş',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF212121),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Yeni not eklemek için + butonuna tıklayın.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF757575),
            ),
          ),
        ],
      ),
    );
  }

  void _createNoteInFolder() {
    // Show dialog to enter note name
    final TextEditingController nameController = TextEditingController();
    showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Yeni Not'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(hintText: 'Not Adı'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context, nameController.text);
              },
              child: const Text('Oluştur'),
            ),
          ],
        );
      },
    ).then((result) async {
      if (result != null && result.isNotEmpty) {
        // Create the note directly in the folder
        final note = await _vaultService.createNoteInFolder(widget.folderId, result, '');
        if (note != null) {
          _loadItems();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Not oluşturulurken hata oluştu')),
          );
        }
      }
    });
  }

  void _showFolderContextMenu(VaultItem folder) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return custom.ContextMenuSheet(
          item: folder,
          onActionSelected: (action) async {
            Navigator.pop(context); // Close the bottom sheet
            
            switch (action) {
              case custom.ContextAction.rename:
                await _renameFolder(folder);
                break;
              case custom.ContextAction.delete:
                // Kilitli değilse veya geçici olarak açılmışsa silmeye izin ver
                if (!folder.isLocked || _vaultService.isFolderTemporarilyUnlocked(folder.id)) {
                  // Kilitli klasör için ekstra onay iste
                  bool shouldDelete = true;
                  if (folder.isLocked) {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('⚠️ Dikkat'),
                        content: const Text(
                          'Bu klasör kilitli! Silmek istediğinize emin misiniz?\n\n'
                          'Bu işlem geri alınamaz.'
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('İptal'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: TextButton.styleFrom(foregroundColor: Colors.red),
                            child: const Text('Evet, Sil'),
                          ),
                        ],
                      ),
                    );
                    shouldDelete = confirmed == true;
                  }
                  
                  if (shouldDelete) {
                    final result = await _vaultService.deleteItem(folder.id);
                    if (result) {
                      Navigator.pop(context); // Go back to vault screen
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Klasör silindi')),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Klasör silinirken hata oluştu')),
                      );
                    }
                  }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Kilitli klasörler silinemez. Önce kilidi açın.')),
                  );
                }
                break;
              case custom.ContextAction.lock:
                // Show PIN input dialog
                _showPinInputDialog(folder);
                break;
              case custom.ContextAction.unlock:
                // Show unlock dialog
                _showUnlockFolderDialog(folder);
                break;
              case custom.ContextAction.share:
                // Implement share functionality
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Paylaş özelliği yakında eklenecek')),
                );
                break;
              case custom.ContextAction.openWith:
                // Open with functionality is not applicable for folders
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Klasörler için "Birlikte Aç" özelliği kullanılamaz')),
                );
                break;
              case custom.ContextAction.details:
                // Show details dialog
                _showItemDetails(folder);
                break;
              case custom.ContextAction.favorite:
                // Toggle favorite
                final success = await _vaultService.toggleFavorite(folder.id, parentFolderId: widget.folderId);
                if (success) {
                  _loadItems();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(folder.isFavorite ? 'Favorilerden çıkarıldı' : 'Favorilere eklendi'),
                      ),
                    );
                  }
                }
                break;
              case custom.ContextAction.color:
                // Renk değiştirme
                break;
              case custom.ContextAction.move:
                // Taşı/Kopyala
                break;
              case custom.ContextAction.notes:
                // Notlar
                break;
            }
          },
        );
      },
    );
  }

  Future<void> _renameFolder(VaultItem folder) async {
    final TextEditingController nameController = TextEditingController(text: folder.name);
    final result = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Yeniden Adlandır'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(hintText: 'Yeni Ad'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, nameController.text),
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );
    
    if (result != null && result.isNotEmpty && result != folder.name) {
      final updatedItem = await _vaultService.renameItem(folder.id, result);
      if (updatedItem != null) {
        _loadFolderInfo();
        _loadItems();
      }
    }
  }

  void _bulkMove() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${_selectedItems.length} öğe taşınacak - Özellik geliştiriliyor')),
    );
  }

  void _bulkFavorite() async {
    for (final id in _selectedItems) {
      await _vaultService.toggleFavorite(id, parentFolderId: widget.folderId);
    }
    setState(() {
      _isSelectionMode = false;
      _selectedItems.clear();
    });
    _loadItems();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Öğeler favorilere eklendi')),
      );
    }
  }

  void _bulkDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Toplu Silme'),
        content: Text('${_selectedItems.length} öğeyi silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      for (final id in _selectedItems) {
        await _vaultService.deleteItemInFolder(widget.folderId, id);
      }
      setState(() {
        _isSelectionMode = false;
        _selectedItems.clear();
      });
      _loadItems();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Öğeler silindi')),
        );
      }
    }
  }

  Widget _buildItemTile(VaultItem item) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSelected = _selectedItems.contains(item.id);
    IconData iconData = _getItemIcon(item);
        
    return GestureDetector(
      onTap: () {
        // Handle selection mode
        if (_isSelectionMode) {
          setState(() {
            if (isSelected) {
              _selectedItems.remove(item.id);
            } else {
              _selectedItems.add(item.id);
            }
          });
          return;
        }
        
        // Handle item tap
        if (item.type == VaultItemType.folder) {
          // Check if folder is locked or temporarily unlocked
          if (item.isLocked && !_vaultService.isFolderTemporarilyUnlocked(item.id)) {
            _showUnlockFolderDialog(item);
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => FolderContentsScreen(folderId: item.id),
              ),
            ).then((_) => _loadItems());
          }
        } else {
          // Open note editor or file viewer based on file type
          _openItem(item);
        }
      },
      onLongPress: () {
        // Show context menu on long press
        if (!_vaultService.isFolderTemporarilyUnlocked(item.id) && item.isLocked && item.type == VaultItemType.folder) {
          _showUnlockFolderDialog(item);
        } else {
          _showContextMenu(item);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.white : Colors.black).withOpacity(0.05),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            if (_isSelectionMode)
              Checkbox(
                value: isSelected,
                onChanged: (value) {
                  setState(() {
                    if (value == true) {
                      _selectedItems.add(item.id);
                    } else {
                      _selectedItems.remove(item.id);
                    }
                  });
                },
                activeColor: const Color(0xFF13B9A5),
              )
            else
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF13B9A5).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(iconData, color: const Color(0xFF13B9A5)),
              ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Son düzenleme: ${item.modifiedAt.toString().split(' ')[0]}',
                    style: TextStyle(
                      fontSize: 14,
                      color: theme.textTheme.bodySmall?.color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  // Show lock icon if item is locked
                  if (item.isLocked && !_vaultService.isFolderTemporarilyUnlocked(item.id))
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Icon(Icons.lock, size: 16, color: Colors.red),
                    ),
                  // Show temporary unlock indicator
                  if (item.isLocked && _vaultService.isFolderTemporarilyUnlocked(item.id))
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Icon(Icons.lock_open, size: 16, color: Colors.green),
                    ),
                ],
              ),
            ),
            if (item.isFavorite)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.star, size: 20, color: Color(0xFFFFD700)),
              ),
            const Icon(
              Icons.chevron_right,
              color: Color(0xFFBDBDBD),
            ),
          ],
        ),
      ),
    );
  }

  void _showUnlockFolderDialog(VaultItem folder) {
    final LocalAuthentication auth = LocalAuthentication();
    TextEditingController pinController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Klasör Kilidi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Klasörü açmak için PIN girin (30 saniyeliğine erişim izni verilecek)'),
              const SizedBox(height: 16),
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(hintText: 'PIN'),
              ),
              const SizedBox(height: 16),
              // Add biometric option if available
              FutureBuilder<bool>(
                future: auth.canCheckBiometrics,
                builder: (context, snapshot) {
                  if (snapshot.data == true) {
                    return ElevatedButton.icon(
                      onPressed: () async {
                        try {
                          print('Attempting biometric authentication...');
                          final bool didAuthenticate = await auth.authenticate(
                            localizedReason: 'Klasörü açmak için parmak izinizi okutun',
                            options: const AuthenticationOptions(
                              stickyAuth: true,
                              biometricOnly: false, // Allow PIN/pattern as fallback
                            ),
                          );
                          
                          print('Biometric auth result: $didAuthenticate');
                          
                          if (didAuthenticate) {
                            // Biometric authentication successful - bypass PIN check
                            // Temporarily unlock the folder directly
                            _vaultService.temporaryUnlockWithBiometric(folder.id);
                            print('Folder unlocked with biometric auth');
                            
                            if (context.mounted) {
                              Navigator.pop(context);
                              // Navigate to folder
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => FolderContentsScreen(folderId: folder.id),
                                ),
                              ).then((_) => _loadItems());
                              
                              // Show a message that the folder is temporarily unlocked
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Klasör 30 saniyeliğine açıldı')),
                              );
                            }
                          } else if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Kimlik doğrulama iptal edildi')),
                            );
                          }
                        } catch (e) {
                          print('Biometric auth error: $e');
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Biyometrik doğrulama hatası: $e')),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Biyometrik Kimlik Doğrulama'),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () async {
                if (pinController.text.length == 4) {
                  final result = await _vaultService.unlockFolder(folder.id, pinController.text);
                  if (result) {
                    Navigator.pop(context);
                    // Navigate to folder without updating the folder status
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => FolderContentsScreen(folderId: folder.id),
                      ),
                    ).then((_) => _loadItems());
                    
                    // Show a message that the folder is temporarily unlocked
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Klasör 30 saniyeliğine açıldı')),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Yanlış PIN')),
                    );
                  }
                }
              },
              child: const Text('Aç'),
            ),
          ],
        );
      },
    );
  }

  IconData _getItemIcon(VaultItem item) {
    if (item.type == VaultItemType.folder) {
      return Icons.folder;
    }
    
    // Determine icon based on file extension
    if (item.fileExtension != null) {
      switch (item.fileExtension!.toLowerCase()) {
        case '.txt':
          return Icons.description;
        case '.jpg':
        case '.jpeg':
        case '.png':
        case '.gif':
          return Icons.image;
        case '.mp4':
        case '.avi':
        case '.mov':
          return Icons.video_library;
        case '.mp3':
        case '.wav':
        case '.flac':
          return Icons.audiotrack;
        case '.pdf':
          return Icons.picture_as_pdf;
        default:
          return Icons.insert_drive_file;
      }
    }
    
    // Default icon for notes
    return Icons.description;
  }

  void _openItem(VaultItem item) async {
    if (item.fileExtension != null) {
      // Handle different file types
      switch (item.fileExtension!.toLowerCase()) {
        case '.txt':
          // Open text files in editor
          final content = await _vaultService.getNoteContent(item.id);
          if (content != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => NoteEditorScreen(
                  noteId: item.id,
                  noteName: item.name,
                  initialContent: content,
                  onSave: (updatedContent) async {
                    await _vaultService.updateNoteContent(item.id, updatedContent);
                    _loadItems();
                  },
                ),
              ),
            ).then((_) => _loadItems());
          }
          break;
        case '.jpg':
        case '.jpeg':
        case '.png':
        case '.gif':
          // Open image with device's default image viewer
          _openFileWithExternalApp(item);
          break;
        case '.mp4':
        case '.avi':
        case '.mov':
          // Open video with device's default video player
          _openFileWithExternalApp(item);
          break;
        case '.mp3':
        case '.wav':
        case '.flac':
          // Open audio with device's default audio player
          _openFileWithExternalApp(item);
          break;
        default:
          // Open with device's default app for this file type
          _openFileWithExternalApp(item);
      }
    } else {
      // Open regular notes in editor
      final content = await _vaultService.getNoteContent(item.id);
      if (content != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => NoteEditorScreen(
              noteId: item.id,
              noteName: item.name,
              initialContent: content,
              onSave: (updatedContent) async {
                await _vaultService.updateNoteContent(item.id, updatedContent);
                _loadItems();
              },
            ),
          ),
        ).then((_) => _loadItems());
      }
    }
  }

  void _openFileWithExternalApp(VaultItem item) async {
    try {
      // Get the file path
      final filePath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.dat';
      final file = File(filePath);
      
      print('Opening file: $filePath');
      print('Item name: ${item.name}');
      print('Item extension: ${item.fileExtension}');
      
      if (await file.exists()) {
        // Important: Use the original file extension from item, not from .dat file
        String filePathWithExtension = filePath;
        
        // If we have the original file extension, we need to consider it for MIME type
        if (item.fileExtension != null && item.fileExtension!.isNotEmpty) {
          // Pass the extension to the open function by creating a temp path with extension
          filePathWithExtension = filePath.replaceAll('.dat', item.fileExtension!);
          print('File path with extension for MIME detection: $filePathWithExtension');
        }
        
        // Open the file with the appropriate app based on file extension
        final result = await MediaFileUtils.openMediaFile(filePath, useChooser: false, originalExtension: item.fileExtension);
        print('Open file result: $result');
        
        // Show message if there was an issue
        if (!result.contains('açıldı') && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result)),
          );
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Dosya bulunamadı')),
          );
        }
      }
    } catch (e) {
      print('Error opening file: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dosya açılırken hata oluştu: $e')),
        );
      }
    }
  }

  void _openFileWithChooser(VaultItem item) async {
    try {
      // Get the file path
      final filePath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.dat';
      final file = File(filePath);
      
      print('Opening file with chooser: $filePath');
      print('Item name: ${item.name}');
      print('Item extension: ${item.fileExtension}');
      
      if (await file.exists()) {
        // Open the file with the "Open With" dialog - use original extension
        final result = await MediaFileUtils.openMediaFile(filePath, useChooser: true, originalExtension: item.fileExtension);
        print('Open with chooser result: $result');
        
        // Show message if there was an issue
        if (!result.contains('açıldı') && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result)),
          );
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Dosya bulunamadı')),
          );
        }
      }
    } catch (e) {
      print('Error opening file with chooser: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dosya açılırken hata oluştu: $e')),
        );
      }
    }
  }

  void _showItemDetails(VaultItem item) async {
    String filePath;
    int fileSize = 0;
    String fileType = '';
    
    // Determine file path and get file info
    if (item.type == VaultItemType.folder) {
      filePath = '${_vaultService.vaultPath}/${item.id}';
      fileType = 'Klasör';
      
      // Count items in folder
      try {
        final folderDir = Directory(filePath);
        if (await folderDir.exists()) {
          final items = await _vaultService.getFolderContents(item.id);
          fileSize = items.length;
        }
      } catch (e) {
        // Ignore errors
      }
    } else if (item.fileExtension != null) {
      filePath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.dat';
      fileType = 'Dosya (${item.fileExtension})';
    } else {
      filePath = '${_vaultService.vaultPath}/${widget.folderId}/${item.id}.txt';
      fileType = 'Not';
    }
    
    // Get file size for files
    if (item.type != VaultItemType.folder) {
      try {
        final file = File(filePath);
        if (await file.exists()) {
          fileSize = await file.length();
        }
      } catch (e) {
        // Ignore errors
      }
    }
    
    // Format file size
    String formattedSize;
    if (item.type == VaultItemType.folder) {
      formattedSize = '$fileSize öğe';
    } else {
      if (fileSize < 1024) {
        formattedSize = '$fileSize B';
      } else if (fileSize < 1024 * 1024) {
        formattedSize = '${(fileSize / 1024).toStringAsFixed(2)} KB';
      } else if (fileSize < 1024 * 1024 * 1024) {
        formattedSize = '${(fileSize / (1024 * 1024)).toStringAsFixed(2)} MB';
      } else {
        formattedSize = '${(fileSize / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
      }
    }
    
    // Show details dialog
    if (context.mounted) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Detaylar'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDetailRow('Ad', item.name),
                  const SizedBox(height: 12),
                  _buildDetailRow('Tür', fileType),
                  const SizedBox(height: 12),
                  _buildDetailRow('Boyut', formattedSize),
                  const SizedBox(height: 12),
                  _buildDetailRow('Oluşturulma', '${item.createdAt.day}/${item.createdAt.month}/${item.createdAt.year} ${item.createdAt.hour}:${item.createdAt.minute.toString().padLeft(2, '0')}'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Son Düzenleme', '${item.modifiedAt.day}/${item.modifiedAt.month}/${item.modifiedAt.year} ${item.modifiedAt.hour}:${item.modifiedAt.minute.toString().padLeft(2, '0')}'),
                  const SizedBox(height: 12),
                  _buildDetailRow('Durum', item.isLocked ? 'Kilitli 🔒' : 'Açık 🔓'),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Kapat'),
              ),
            ],
          );
        },
      );
    }
  }
  
  Widget _buildDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            '$label:',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Color(0xFF757575),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF212121),
            ),
          ),
        ),
      ],
    );
  }
}