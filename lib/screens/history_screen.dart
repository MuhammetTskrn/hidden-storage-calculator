import 'package:flutter/material.dart';
import 'package:hesap_makinesi/services/calculator_service.dart';

class HistoryScreen extends StatelessWidget {
  final CalculatorLogic calculator;
  
  const HistoryScreen({super.key, required this.calculator});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F8F8),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Geçmiş',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          if (calculator.history.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.black),
              onPressed: () {
                _showClearHistoryDialog(context);
              },
            ),
        ],
      ),
      body: calculator.history.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: calculator.history.length,
              itemBuilder: (context, index) {
                // Display history in reverse order (newest first)
                final historyItem = calculator.history[calculator.history.length - 1 - index];
                return _buildHistoryItem(historyItem);
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.history,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 20),
          const Text(
            'Henüz geçmiş yok',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF212121),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Hesaplamalar burada görünecek.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF757575),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryItem(String historyItem) {
    return Builder(
      builder: (BuildContext context) {
        return GestureDetector(
          onLongPress: () {
            _showDeleteItemDialog(context, historyItem);
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    historyItem,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF212121),
                      fontFamily: 'RobotoMono',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDeleteItemDialog(BuildContext context, String historyItem) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Öğeyi Sil'),
          content: Text('Bu hesaplamayı silmek istediğinizden emin misiniz?\n\n$historyItem'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () {
                final index = calculator.history.indexOf(historyItem);
                if (index != -1) {
                  calculator.deleteHistoryItem(index);
                  Navigator.pop(context);
                  // Rebuild the screen
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => HistoryScreen(calculator: calculator),
                    ),
                  );
                }
              },
              child: const Text('Sil', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  void _showClearHistoryDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Geçmişi Temizle'),
          content: const Text('Tüm hesaplama geçmişini silmek istediğinizden emin misiniz?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            TextButton(
              onPressed: () {
                calculator.clearHistory();
                Navigator.pop(context);
                // Rebuild the screen
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => HistoryScreen(calculator: calculator),
                  ),
                );
              },
              child: const Text('Temizle'),
            ),
          ],
        );
      },
    );
  }
}