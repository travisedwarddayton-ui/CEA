import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class DocumentAIService {
  // Backend proxy URL (public sandbox URL) - UPDATED
  static const String backendUrl = 'https://5001-ibgws1ydqqz7jfj0fnluh-de59bda9.sandbox.novita.ai/process';
  static const String queryUrl = 'https://5001-ibgws1ydqqz7jfj0fnluh-de59bda9.sandbox.novita.ai/query_latest';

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

  static Future<Map<String, dynamic>> queryLatestDocument({String? certificateId}) async {
    try {
      if (kDebugMode) {
        debugPrint('🔍 Querying database for latest document...');
        if (certificateId != null) {
          debugPrint('   Certificate ID: $certificateId');
        }
      }

      // Build query URL
      final Uri uri = certificateId != null
          ? Uri.parse('$queryUrl?certificate_id=$certificateId')
          : Uri.parse(queryUrl);

      // Call backend query endpoint
      final response = await http.get(uri).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw Exception('Database query timeout after 10 seconds');
        },
      );

      if (kDebugMode) {
        debugPrint('   Response status: ${response.statusCode}');
      }

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body) as Map<String, dynamic>;

        if (result['success'] == true) {
          if (kDebugMode) {
            debugPrint('✅ Database query successful!');
            debugPrint('   Document ID: ${result['data']['id']}');
            debugPrint('   Matricula: ${result['data']['matricula']}');
            debugPrint('   File name: ${result['data']['file_name']}');
          }

          return {
            'success': true,
            'data': result['data'] as Map<String, dynamic>,
          };
        } else {
          throw Exception(result['error'] ?? 'Unknown error from database query');
        }
      } else if (response.statusCode == 404) {
        if (kDebugMode) {
          debugPrint('⚠️ No records found in database');
        }
        return {
          'success': false,
          'error': 'No records found',
        };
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
        debugPrint('❌ Error querying database: $e');
      }

      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }
}
