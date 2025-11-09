import 'package:flutter/material.dart';
import 'package:hesap_makinesi/models/vault_item.dart';

enum ContextAction { rename, delete, lock, share, unlock, openWith, details, favorite, color, move, notes }

class ContextMenuSheet extends StatelessWidget {
  final VaultItem item;
  final Function(ContextAction) onActionSelected;
  
  const ContextMenuSheet({
    super.key,
    required this.item,
    required this.onActionSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF2C2C2C),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text(
                item.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            
            // Menu items
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildMenuItem(
                  context,
                  icon: Icons.open_in_new,
                  label: 'Birlikte Aç',
                  iconColor: const Color(0xFF50E3C2),
                  onTap: () => onActionSelected(ContextAction.openWith),
                ),
                _buildMenuItem(
                  context,
                  icon: Icons.share,
                  label: 'Paylaş',
                  iconColor: const Color(0xFF50E3C2),
                  onTap: () => onActionSelected(ContextAction.share),
                ),
                _buildMenuItem(
                  context,
                  icon: Icons.edit,
                  label: 'Yeniden Adlandır',
                  iconColor: const Color(0xFF50E3C2),
                  onTap: () => onActionSelected(ContextAction.rename),
                ),
                _buildMenuItem(
                  context,
                  icon: item.isLocked ? Icons.lock_open : Icons.lock,
                  label: item.isLocked ? 'Kilidi Aç' : 'Kilitle',
                  iconColor: const Color(0xFF50E3C2),
                  onTap: () => onActionSelected(
                    item.isLocked ? ContextAction.unlock : ContextAction.lock
                  ),
                ),
                _buildMenuItem(
                  context,
                  icon: item.isFavorite ? Icons.star : Icons.star_border,
                  label: item.isFavorite ? 'Favorilerden Çıkar' : 'Favorilere Ekle',
                  iconColor: item.isFavorite ? const Color(0xFFFFD700) : const Color(0xFF50E3C2),
                  onTap: () => onActionSelected(ContextAction.favorite),
                ),
                if (item.type == VaultItemType.folder)
                  _buildMenuItem(
                    context,
                    icon: Icons.color_lens,
                    label: 'Renk Değiştir',
                    iconColor: const Color(0xFF50E3C2),
                    onTap: () => onActionSelected(ContextAction.color),
                  ),
                _buildMenuItem(
                  context,
                  icon: Icons.drive_file_move,
                  label: 'Taşı/Kopyala',
                  iconColor: const Color(0xFF50E3C2),
                  onTap: () => onActionSelected(ContextAction.move),
                ),
                _buildMenuItem(
                  context,
                  icon: Icons.note_add,
                  label: 'Not Ekle',
                  iconColor: const Color(0xFF50E3C2),
                  onTap: () => onActionSelected(ContextAction.notes),
                ),
                _buildMenuItem(
                  context,
                  icon: Icons.info,
                  label: 'Detaylar',
                  iconColor: const Color(0xFF50E3C2),
                  onTap: () => onActionSelected(ContextAction.details),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFF4A4A4A),
                  indent: 24,
                  endIndent: 24,
                ),
                _buildMenuItem(
                  context,
                  icon: Icons.delete,
                  label: 'Sil',
                  iconColor: const Color(0xFFE94E77),
                  onTap: () => onActionSelected(ContextAction.delete),
                ),
              ],
            ),
            
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(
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
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: label == 'Sil' ? const Color(0xFFE94E77) : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}