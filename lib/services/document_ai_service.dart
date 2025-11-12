import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class DocumentAIService {
  // Backend proxy URL (public sandbox URL) - UPDATED
  static const String backendUrl = 'https://5001-i8dybaps6gjozlrqacaef-b32ec7bb.sandbox.novita.ai/process';

  static Future<Map<String, dynamic>> processDocument(Uint8List pdfBytes, {String? filename}) async {
    try {
      if (kDebugMode) {
        debugPrint('📄 Processing document with Google Document AI...');
        debugPrint('   Document size: ${pdfBytes.length} bytes');
        debugPrint('   Filename: ${filename ?? "unknown.pdf"}');
        debugPrint('   Backend URL: $backendUrl');
      }

      // Convert PDF bytes to base64
      final base64Pdf = base64Encode(pdfBytes);

      if (kDebugMode) {
        debugPrint('   Base64 size: ${base64Pdf.length} characters');
      }

      // Call backend proxy
      final response = await http.post(
        Uri.parse(backendUrl),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'pdf_base64': base64Pdf,
          'filename': filename ?? 'unknown.pdf',
        }),
      ).timeout(
        const Duration(seconds: 60),
        onTimeout: () {
          throw Exception('Document processing timeout after 60 seconds');
        },
      );

      if (kDebugMode) {
        debugPrint('   Response status: ${response.statusCode}');
      }

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body) as Map<String, dynamic>;

        if (result['success'] == true) {
          if (kDebugMode) {
            debugPrint('✅ Document processed successfully!');
            debugPrint('   Entities: ${(result['entities'] as List).length}');
            debugPrint('   All boxes: ${(result['all_boxes'] as List?)?.length ?? 0}');
            debugPrint('   Fields extracted: ${(result['data'] as Map).length}');
          }

          return {
            'success': true,
            'data': result['data'] as Map<String, dynamic>,
            'entities': result['entities'] as List,
            'all_boxes': result['all_boxes'] as List?,  // All bounding boxes
            'total_pages': result['total_pages'],
            'total_boxes': result['total_boxes'],
          };
        } else {
          throw Exception(result['error'] ?? 'Unknown error from backend');
        }
      } else {
        final errorBody = response.body;
        if (kDebugMode) {
          debugPrint('❌ Backend error: ${response.statusCode}');
          debugPrint('   Error body: $errorBody');
        }
        throw Exception('Backend error: ${response.statusCode} - $errorBody');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('❌ Error processing document: $e');
      }

      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }
}
