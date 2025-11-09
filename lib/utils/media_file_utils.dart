import 'package:open_filex/open_filex.dart';
import 'dart:io';

/// Utility class for opening media files with appropriate applications
class MediaFileUtils {
  /// Opens a media file with the appropriate application based on file extension
  /// 
  /// [filePath] - The full path to the file to open
  /// [useChooser] - If true, shows the "Open With" dialog; if false, uses default app
  /// [originalExtension] - The original file extension (e.g., ".mp4") if different from file path
  static Future<String> openMediaFile(String filePath, {bool useChooser = false, String? originalExtension}) async {
    // Use original extension if provided, otherwise get from file path
    String extension;
    if (originalExtension != null && originalExtension.isNotEmpty) {
      extension = originalExtension.toLowerCase();
      print('Using original extension: $extension');
    } else {
      extension = filePath.toLowerCase();
      print('Using file path for extension: $extension');
    }
    
    // Check if file exists
    final file = File(filePath);
    if (!await file.exists()) {
      return 'Dosya bulunamadı';
    }
    
    try {
      OpenResult result;
      
      if (extension.endsWith(".jpg") || 
          extension.endsWith(".jpeg") || 
          extension.endsWith(".png") || 
          extension.endsWith(".gif") ||
          extension.endsWith(".webp") ||
          extension.endsWith(".bmp")) {
        // Open image files with gallery/image viewer
        result = await OpenFilex.open(filePath, type: "image/*");
      } else if (extension.endsWith(".mp4") || 
                 extension.endsWith(".mov") || 
                 extension.endsWith(".avi") || 
                 extension.endsWith(".mkv") ||
                 extension.endsWith(".wmv") ||
                 extension.endsWith(".3gp") ||
                 extension.endsWith(".flv")) {
        // Open video files - Use general video MIME type
        result = await OpenFilex.open(filePath, type: "video/*");
      } else if (extension.endsWith(".mp3") || 
                 extension.endsWith(".wav") || 
                 extension.endsWith(".flac") || 
                 extension.endsWith(".aac") ||
                 extension.endsWith(".m4a") ||
                 extension.endsWith(".ogg")) {
        // Open audio files with music player
        result = await OpenFilex.open(filePath, type: "audio/*");
      } else if (extension.endsWith(".pdf")) {
        // Open PDF files with PDF viewer
        result = await OpenFilex.open(filePath, type: "application/pdf");
      } else if (extension.endsWith(".txt")) {
        // Open text files
        result = await OpenFilex.open(filePath, type: "text/plain");
      } else {
        // For other file types or unknown types, let Android decide
        // Don't specify MIME type to avoid forcing specific apps
        result = await OpenFilex.open(filePath);
      }
      
      print('File open result: ${result.type} - ${result.message}');
      
      // Check result and return appropriate message
      if (result.type == ResultType.done) {
        return 'Dosya açıldı';
      } else if (result.type == ResultType.noAppToOpen) {
        return 'Bu dosyayı açabilecek uygulama bulunamadı';
      } else if (result.type == ResultType.fileNotFound) {
        return 'Dosya bulunamadı';
      } else if (result.type == ResultType.permissionDenied) {
        return 'İzin reddedildi';
      } else {
        return result.message;
      }
    } catch (e) {
      print('Error opening file: $e');
      // Last attempt: try to open without any MIME type specification
      try {
        final result = await OpenFilex.open(filePath);
        return result.message;
      } catch (e2) {
        return 'Dosya açılırken hata oluştu: $e2';
      }
    }
  }
}