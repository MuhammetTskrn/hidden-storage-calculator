import 'package:flutter/material.dart';

class NoteEditorScreen extends StatefulWidget {
  final String noteId;
  final String noteName;
  final String initialContent;
  final Function(String) onSave;

  const NoteEditorScreen({
    super.key,
    required this.noteId,
    required this.noteName,
    required this.initialContent,
    required this.onSave,
  });

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late TextEditingController _controller;
  late String _content;

  @override
  void initState() {
    super.initState();
    // Extract content without the header
    _content = _extractContentWithoutHeader(widget.initialContent);
    _controller = TextEditingController(text: _content);
  }

  String _extractContentWithoutHeader(String content) {
    final lines = content.split('\n');
    if (lines.length > 2 && lines[0].startsWith('Son Düzenleme:')) {
      // Skip the first two lines (header and empty line)
      return lines.skip(2).join('\n');
    }
    return content;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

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
        title: Text(
          widget.noteName,
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.save, color: Colors.black),
            onPressed: () {
              widget.onSave(_controller.text);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Not kaydedildi')),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: _controller,
          maxLines: null,
          expands: true,
          textAlignVertical: TextAlignVertical.top,
          decoration: const InputDecoration(
            border: InputBorder.none,
            hintText: 'Notunuzu buraya yazın...',
          ),
          style: const TextStyle(
            fontSize: 16,
            color: Color(0xFF212121),
          ),
        ),
      ),
    );
  }
}