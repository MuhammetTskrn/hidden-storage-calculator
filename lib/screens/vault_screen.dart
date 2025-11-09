import 'package:flutter/material.dart';
import 'package:hesap_makinesi/models/vault_item.dart';
import 'package:hesap_makinesi/services/vault_service.dart';
import 'package:hesap_makinesi/services/theme_service.dart';
import 'package:hesap_makinesi/screens/folder_contents_screen.dart';
import 'package:hesap_makinesi/screens/trash_screen.dart';
import 'package:hesap_makinesi/screens/note_editor_screen.dart';
import 'package:hesap_makinesi/widgets/context_menu_sheet.dart' as custom;
import 'package:hesap_makinesi/models/sort_options.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final VaultService _vaultService = VaultService(); // This correctly uses the singleton
  List<VaultItem> _items = [];
  bool _isLoading = true;
  SortType _currentSort = SortType.nameAsc;
  bool _showFavoritesFirst = true;
  bool _isGridView = true; // Grid/Liste görünüm toggle

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      final items = await _vaultService.getVaultItems(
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
      // Handle error
    }
  }

  Future<void> _createFolder() async {
    // Show dialog to enter folder name
    final TextEditingController nameController = TextEditingController();
    final result = await showDialog<String>(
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
              onPressed: () => Navigator.pop(context, nameController.text),
              child: const Text('Oluştur'),
            ),
          ],
        );
      },
    );
    
    if (result != null && result.isNotEmpty) {
      final folder = await _vaultService.createFolder(result);
      if (folder != null) {
        _loadItems();
      }
    }
  }

  Future<void> _createNote() async {
    // Show dialog to enter note name
    final TextEditingController nameController = TextEditingController();
    final result = await showDialog<String>(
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
              onPressed: () => Navigator.pop(context, nameController.text),
              child: const Text('Oluştur'),
            ),
          ],
        );
      },
    );
    
    if (result != null && result.isNotEmpty) {
      final note = await _vaultService.createNote(result, '');
      if (note != null && mounted) {
        // Open the note editor immediately
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => NoteEditorScreen(
              noteId: note.id,
              noteName: result,
              initialContent: '',
              onSave: (content) async {
                await _vaultService.updateNoteContent(note.id, content);
              },
            ),
          ),
        ).then((_) => _loadItems());
      } else {
        // Hata durumunda mesaj göster
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Not oluşturulamadı. Lütfen kasayı açtığınızdan emin olun.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _openItem(VaultItem item) async {
    if (item.type == VaultItemType.folder) {
      // Check if folder is locked
      if (item.isLocked && !_vaultService.isFolderTemporarilyUnlocked(item.id)) {
        // Show unlock dialog for locked folders
        _showUnlockFolderDialog(item);
      } else {
        // Open folder contents for unlocked folders
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FolderContentsScreen(folderId: item.id),
          ),
        ).then((_) => _loadItems());
      }
    } else {
      // Open note editor
      final content = await _vaultService.getNoteContent(item.id) ?? '';
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => NoteEditorScreen(
              noteId: item.id,
              noteName: item.name,
              initialContent: content,
              onSave: (content) async {
                await _vaultService.updateNoteContent(item.id, content);
              },
            ),
          ),
        ).then((_) => _loadItems());
      }
    }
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
                await _renameItem(item);
                break;
              case custom.ContextAction.delete:
                // Kilitli değilse veya geçici olarak açılmışsa silmeye izin ver
                if (!item.isLocked || _vaultService.isFolderTemporarilyUnlocked(item.id)) {
                  // Kilitli öğe için ekstra onay iste
                  bool shouldProceed = true;
                  if (item.isLocked) {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('⚠️ Dikkat'),
                        content: Text(
                          'Bu ${item.type == VaultItemType.folder ? "klasör" : "dosya"} kilitli! '
                          'Silmek istediğinize emin misiniz?\n\n'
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
                    shouldProceed = confirmed == true;
                  }
                  
                  if (shouldProceed) {
                    // Show confirmation dialog before deleting
                    final deleteResult = await _showDeleteConfirmationDialog(item.name);
                    if (deleteResult != null && deleteResult['confirmed'] == true) {
                    final useTrash = deleteResult['useTrash'] ?? false;
                    bool success = false;
                    
                    if (useTrash) {
                      // Çöp kutusuna taşı
                      final metadataPath = '${_vaultService.vaultPath}/${item.id}.meta';
                      String contentPath;
                      
                      if (item.type == VaultItemType.folder) {
                        contentPath = '${_vaultService.vaultPath}/${item.id}';
                      } else if (item.fileExtension != null) {
                        contentPath = '${_vaultService.vaultPath}/${item.id}.dat';
                      } else {
                        contentPath = '${_vaultService.vaultPath}/${item.id}.txt';
                      }
                      
                      success = await _vaultService.trashService.moveToTrash(
                        itemId: item.id,
                        name: item.name,
                        metadataPath: metadataPath,
                        contentPath: contentPath,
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
                      success = await _vaultService.deleteItem(item.id);
                      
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
                  }
                } else {
                  // Kilitli ve geçici olarak da açılmamış
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Kilitli öğeler silinemez. Önce kilidi açın.')),
                    );
                  }
                }
                break;
              case custom.ContextAction.lock:
                if (item.type == VaultItemType.folder) {
                  // Show PIN input dialog
                  await _showPinInputDialog(item);
                }
                break;
              case custom.ContextAction.unlock:
                if (item.type == VaultItemType.folder) {
                  // Show unlock dialog
                  _showUnlockFolderDialog(item);
                }
                break;
              case custom.ContextAction.share:
                // Implement share functionality
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Paylaş özelliği yakında eklenecek')),
                );
                break;
              case custom.ContextAction.openWith:
                // Open with functionality is not applicable for vault items
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('"Birlikte Aç" özelliği klasör içeriğinde kullanılabilir')),
                );
                break;
              case custom.ContextAction.details:
                // Show item details
                _showItemDetails(item);
                break;
              case custom.ContextAction.favorite:
                // Toggle favorite
                final success = await _vaultService.toggleFavorite(item.id);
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
                // Show color picker
                await _showColorPicker(item);
                break;
              case custom.ContextAction.move:
                // Taşı/Kopyala
                break;
              case custom.ContextAction.notes:
                // Notlar ve etiketler
                break;
            }
          },
        );
      },
    );
  }

  Future<void> _showMoveDialog(VaultItem item) async {
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Taşı veya Kopyala'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.drive_file_move, color: Colors.blue),
              title: const Text('Taşı'),
              subtitle: const Text('Dosyayı başka klasöre taşı'),
              onTap: () => Navigator.pop(context, 'move'),
            ),
            ListTile(
              leading: const Icon(Icons.copy, color: Colors.green),
              title: const Text('Kopyala'),
              subtitle: const Text('Dosyanın kopyasını oluştur'),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
          ],
        ),
      ),
    );

    if (action != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(action == 'move' 
              ? 'Taşıma özelliği tam versiyonda eklenecek' 
              : 'Kopyalama özelliği tam versiyonda eklenecek'),
        ),
      );
    }
  }

  Future<void> _showNotesDialog(VaultItem item) async {
    final TextEditingController notesController = TextEditingController(text: item.notes ?? '');
    final TextEditingController tagsController = TextEditingController(text: item.tags.join(', '));

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Not ve Etiketler'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: notesController,
              decoration: const InputDecoration(
                labelText: 'Not',
                hintText: 'Buraya notunuzu yazın...',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: tagsController,
              decoration: const InputDecoration(
                labelText: 'Etiketler',
                hintText: 'etiket1, etiket2, etiket3',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, {
              'notes': notesController.text,
              'tags': tagsController.text,
            }),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (result != null) {
      final tags = result['tags'].toString().split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      final notes = result['notes'].toString();
      
      final success = await _vaultService.updateNotesAndTags(item.id, notes, tags);
      if (success) {
        _loadItems();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Not ve etiketler kaydedildi')),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kaydetme hatası'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _showColorPicker(VaultItem item) async {
    final colors = {
      'Varsayılan': null,
      'Kırmızı': '#FF5252',
      'Turuncu': '#FF9800',
      'Sarı': '#FFD700',
      'Yeşil': '#4CAF50',
      'Mavi': '#2196F3',
      'Mor': '#9C27B0',
      'Pembe': '#E91E63',
      'Kahverengi': '#795548',
    };

    // String veya null dönebilir, 'SELECTED' marker'ı ile gerçek seçimi belirtiyoruz
    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Klasör Rengi Seç'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: colors.entries.map((entry) {
              return ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: entry.value != null 
                        ? Color(int.parse(entry.value!.replaceFirst('#', '0xFF')))
                        : const Color(0xFF13B9A5),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey, width: 2),
                  ),
                ),
                title: Text(entry.key),
                onTap: () => Navigator.pop(context, {'selected': true, 'color': entry.value}),
              );
            }).toList(),
          ),
        ),
      ),
    );

    // Sadece renk seçilirse işlem yap (iptal edilirse result null olur)
    if (result != null && result['selected'] == true) {
      final selectedColor = result['color'] as String?;
      final success = await _vaultService.changeFolderColor(item.id, selectedColor ?? '');
      if (success) {
        _loadItems();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Klasör rengi değiştirildi')),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Renk değiştirilemedi'), backgroundColor: Colors.red),
          );
        }
      }
    }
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
              const Text('Klasörü açmak için PIN girin'),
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

    /// Shows a confirmation dialog before deleting an item
  /// Returns a Map with 'confirmed' (bool) and 'useTrash' (bool)
  Future<Map<String, bool>?> _showDeleteConfirmationDialog(String itemName) async {
    bool useTrash = _vaultService.trashService.useTrash;
    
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

  Future<void> _showPinInputDialog(VaultItem item) async {
    final TextEditingController pinController = TextEditingController();
    
    final result = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('4 Haneli PIN Girin'),
          content: TextField(
            controller: pinController,
            keyboardType: TextInputType.number,
            maxLength: 4,
            decoration: const InputDecoration(hintText: 'PIN'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () {
                if (pinController.text.length == 4) {
                  Navigator.pop(context, pinController.text);
                }
              },
              child: const Text('Kilitle'),
            ),
          ],
        );
      },
    );
    
    if (result != null && result.length == 4) {
      final success = await _vaultService.lockFolder(item.id, result);
      if (success) {
        _loadItems();
      }
    }
  }

  void _showSearch() {
    // Implement search functionality
    showSearch(
      context: context,
      delegate: _VaultSearchDelegate(_items),
    );
  }

  void _showItemDetails(VaultItem item) async {
    String fileType = item.type == VaultItemType.folder ? 'Klasör' : 'Not';
    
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Gizli Kasa'),
        centerTitle: true,
        actions: [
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
          IconButton(
            icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view),
            onPressed: () {
              setState(() {
                _isGridView = !_isGridView;
              });
            },
            tooltip: _isGridView ? 'Liste Görünümü' : 'Grid Görünümü',
          ),
          IconButton(
            icon: Icon(
              Provider.of<ThemeService>(context).isDarkMode 
                  ? Icons.light_mode 
                  : Icons.dark_mode,
            ),
            onPressed: () {
              Provider.of<ThemeService>(context, listen: false).toggleTheme();
            },
            tooltip: 'Tema Değiştir',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TrashScreen(),
                ),
              );
            },
            tooltip: 'Çöp Kutusu',
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: _showSearch,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Akıllı Kategoriler
                  _buildSmartCategories(),
                  
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Tüm Öğeler',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  
                  // Dosya Listesi
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _isGridView
                        ? GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 1,
                      ),
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return _buildVaultItem(item, index);
                      },
                    )
                  : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _items.length,
                            itemBuilder: (context, index) {
                              final item = _items[index];
                              return _buildListItem(item);
                            },
                          ),
                  ),
                ],
              ),
            ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: "btn1",
            onPressed: _createNote,
            mini: true,
            backgroundColor: const Color(0xFF13B9A5).withOpacity(0.2),
            child: const Icon(Icons.description, color: Color(0xFF13B9A5)),
          ),
          const SizedBox(height: 16),
          FloatingActionButton(
            heroTag: "btn2",
            onPressed: _createFolder,
            backgroundColor: const Color(0xFF13B9A5),
            child: const Icon(Icons.create_new_folder, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildSmartCategories() {
    // Kategorileri hesapla
    final favoriteItems = _items.where((item) => item.isFavorite).length;
    
    final largeFiles = _items.where((item) {
      return item.type != VaultItemType.folder;
    }).length;
    
    final mediaFiles = _items.where((item) {
      if (item.type == VaultItemType.folder) return false;
      final ext = item.name.toLowerCase();
      return ext.endsWith('.jpg') || ext.endsWith('.png') || 
             ext.endsWith('.mp4') || ext.endsWith('.mov') ||
             ext.endsWith('.jpeg') || ext.endsWith('.gif');
    }).length;
    
    final documents = _items.where((item) {
      if (item.type == VaultItemType.folder) return false;
      final ext = item.name.toLowerCase();
      return ext.endsWith('.pdf') || ext.endsWith('.doc') || 
             ext.endsWith('.docx') || ext.endsWith('.txt');
    }).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Akıllı Kategoriler',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        SizedBox(
          height: 140,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _buildCategoryCard(
                icon: Icons.star,
                title: 'Favoriler',
                count: favoriteItems,
                color: const Color(0xFFFFD700),
                onTap: () => _showCategoryItems('favorites'),
              ),
              const SizedBox(width: 12),
              _buildCategoryCard(
                icon: Icons.storage,
                title: 'Tüm Dosyalar',
                count: largeFiles,
                color: const Color(0xFFFF9800),
                onTap: () => _showCategoryItems('large'),
              ),
              const SizedBox(width: 12),
              _buildCategoryCard(
                icon: Icons.photo_library,
                title: 'Medya',
                count: mediaFiles,
                color: const Color(0xFF2196F3),
                onTap: () => _showCategoryItems('media'),
              ),
              const SizedBox(width: 12),
              _buildCategoryCard(
                icon: Icons.description,
                title: 'Belgeler',
                count: documents,
                color: const Color(0xFF9C27B0),
                onTap: () => _showCategoryItems('documents'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCategoryCard({
    required IconData icon,
    required String title,
    required int count,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3), width: 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 40),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              '$count öğe',
              style: TextStyle(
                fontSize: 12,
                color: color.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCategoryItems(String category) {
    List<VaultItem> filteredItems = [];
    String title = '';

    switch (category) {
      case 'favorites':
        filteredItems = _items.where((item) => item.isFavorite).toList();
        title = 'Favoriler';
        break;
      case 'large':
        filteredItems = _items.where((item) => item.type != VaultItemType.folder).toList();
        title = 'Tüm Dosyalar';
        break;
      case 'media':
        filteredItems = _items.where((item) {
          if (item.type == VaultItemType.folder) return false;
          final ext = item.name.toLowerCase();
          return ext.endsWith('.jpg') || ext.endsWith('.png') || 
                 ext.endsWith('.mp4') || ext.endsWith('.mov') ||
                 ext.endsWith('.jpeg') || ext.endsWith('.gif') ||
                 ext.endsWith('.webp') || ext.endsWith('.bmp');
        }).toList();
        title = 'Medya Dosyaları';
        break;
      case 'documents':
        filteredItems = _items.where((item) {
          if (item.type == VaultItemType.folder) return false;
          final ext = item.name.toLowerCase();
          return ext.endsWith('.pdf') || ext.endsWith('.doc') || 
                 ext.endsWith('.docx') || ext.endsWith('.txt') ||
                 ext.endsWith('.xlsx') || ext.endsWith('.pptx');
        }).toList();
        title = 'Belgeler';
        break;
    }

    if (filteredItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$title kategorisinde öğe bulunamadı')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: filteredItems.length,
            itemBuilder: (context, index) {
              final item = filteredItems[index];
              return ListTile(
                leading: Icon(
                  item.type == VaultItemType.folder ? Icons.folder : Icons.description,
                  color: const Color(0xFF13B9A5),
                ),
                title: Text(item.name),
                subtitle: Text(
                  'Oluşturulma: ${item.createdAt.toString().split(' ')[0]}',
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _openItem(item);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Widget _buildVaultItem(VaultItem item, int index) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    IconData iconData = item.type == VaultItemType.folder 
        ? Icons.folder 
        : Icons.description;
    
    Color iconColor;
    if (item.isLocked && !_vaultService.isFolderTemporarilyUnlocked(item.id)) {
      iconColor = Colors.red;
    } else if (item.type == VaultItemType.folder && item.color != null && item.color!.isNotEmpty) {
      iconColor = Color(int.parse(item.color!.replaceFirst('#', '0xFF')));
    } else {
      iconColor = const Color(0xFF13B9A5);
    }
    
    return GestureDetector(
      onTap: () => _openItem(item),
      onLongPress: () {
        if (!_vaultService.isFolderTemporarilyUnlocked(item.id) && item.isLocked && item.type == VaultItemType.folder) {
          _showUnlockFolderDialog(item);
        } else {
          _showContextMenu(item);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.white : Colors.black).withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(iconData, size: 40, color: iconColor),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    item.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            // Show favorite star if item is favorite
            if (item.isFavorite)
              const Positioned(
                top: 8,
                left: 8,
                child: Icon(Icons.star, size: 20, color: Color(0xFFFFD700)),
              ),
            // Show lock icon if item is locked
            if (item.isLocked && !_vaultService.isFolderTemporarilyUnlocked(item.id))
              const Positioned(
                top: 8,
                right: 8,
                child: Icon(Icons.lock, size: 16, color: Colors.red),
              ),
            // Show temporary unlock indicator
            if (item.isLocked && _vaultService.isFolderTemporarilyUnlocked(item.id))
              const Positioned(
                top: 8,
                right: 8,
                child: Icon(Icons.lock_open, size: 16, color: Colors.green),
              ),
            // Show note indicator if has notes or tags
            if ((item.notes != null && item.notes!.isNotEmpty) || item.tags.isNotEmpty)
              const Positioned(
                bottom: 8,
                right: 8,
                child: Icon(Icons.description, size: 16, color: Colors.blue),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildListItem(VaultItem item) {
    final theme = Theme.of(context);
    
    IconData iconData = item.type == VaultItemType.folder 
        ? Icons.folder 
        : Icons.description;
    
    Color iconColor;
    if (item.isLocked && !_vaultService.isFolderTemporarilyUnlocked(item.id)) {
      iconColor = Colors.red;
    } else if (item.type == VaultItemType.folder && item.color != null && item.color!.isNotEmpty) {
      iconColor = Color(int.parse(item.color!.replaceFirst('#', '0xFF')));
    } else {
      iconColor = const Color(0xFF13B9A5);
    }
    
    return GestureDetector(
      onTap: () => _openItem(item),
      onLongPress: () {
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
              color: (theme.brightness == Brightness.dark ? Colors.white : Colors.black).withOpacity(0.05),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF13B9A5).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Icon(iconData, color: iconColor),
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
                  ),
                  if (item.tags.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 4,
                        children: item.tags.take(3).map((tag) => Chip(
                          label: Text(tag, style: const TextStyle(fontSize: 10)),
                          padding: EdgeInsets.zero,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          backgroundColor: Colors.blue.withOpacity(0.1),
                        )).toList(),
                      ),
                    ),
                ],
              ),
            ),
            if (item.isFavorite)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.star, size: 20, color: Color(0xFFFFD700)),
              ),
            if (item.isLocked && !_vaultService.isFolderTemporarilyUnlocked(item.id))
              const Icon(Icons.lock, size: 20, color: Colors.red),
            const Icon(Icons.chevron_right, color: Color(0xFFBDBDBD)),
          ],
        ),
      ),
    );
  }
}

class _VaultSearchDelegate extends SearchDelegate<String> {
  final List<VaultItem> items;
  
  _VaultSearchDelegate(this.items);

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, '');
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    final results = items.where((item) => 
      item.name.toLowerCase().contains(query.toLowerCase())
    ).toList();
    
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final item = results[index];
        return ListTile(
          leading: Icon(
            item.type == VaultItemType.folder ? Icons.folder : Icons.description,
            color: const Color(0xFF13B9A5),
          ),
          title: Text(item.name),
          onTap: () {
            close(context, '');
            // Handle item selection
          },
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    final suggestions = items.where((item) => 
      item.name.toLowerCase().contains(query.toLowerCase())
    ).toList();
    
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: suggestions.length,
      itemBuilder: (context, index) {
        final item = suggestions[index];
        return ListTile(
          leading: Icon(
            item.type == VaultItemType.folder ? Icons.folder : Icons.description,
            color: const Color(0xFF13B9A5),
          ),
          title: Text(item.name),
          onTap: () {
            query = item.name;
            showResults(context);
          },
        );
      },
    );
  }
}