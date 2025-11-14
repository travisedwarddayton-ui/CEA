import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:grecert_cae_processor/providers/document_provider.dart';
import 'package:grecert_cae_processor/services/document_ai_service.dart';
import 'package:grecert_cae_processor/widgets/pdf_viewer.dart';
import 'package:grecert_cae_processor/models/cae_document.dart';
import 'package:grecert_cae_processor/screens/results_table_screen.dart';

class DocumentViewerScreen extends StatefulWidget {
  final Uint8List pdfBytes;

  const DocumentViewerScreen({
    super.key,
    required this.pdfBytes,
  });

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Auto-process the document after a short delay
    Future.delayed(const Duration(milliseconds: 500), () {
      _processDocument();
    });
  }

  Future<void> _processDocument() async {
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final provider = Provider.of<DocumentProvider>(context, listen: false);
      provider.setProcessing(true);
      provider.updateDocumentStatus(CAEDocumentStatus.processing);

      // Get filename from current document
      final filename = provider.currentDocument?.fileName ?? 'unknown.pdf';

      // Process with Google Document AI
      final result = await DocumentAIService.processDocument(widget.pdfBytes, filename: filename);

      if (result['success'] == true) {
        // Use all_boxes if available (includes all tokens, lines, paragraphs)
        // Otherwise fall back to entities only
        final boxesData = result['all_boxes'] as List? ?? result['entities'] as List;
        
        final boxes = boxesData
            .map((e) => EntityBox.fromJson(e as Map<String, dynamic>))
            .toList();

        // Get certificate_id from result
        final certificateId = result['certificate_id'] as String?;

        provider.setExtractedData(
          result['data'] as Map<String, dynamic>,
          boxes,
          certificateId: certificateId,
        );

        setState(() {
          _isProcessing = false;
        });
      } else {
        throw Exception(result['error'] ?? 'Unknown error');
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isProcessing = false;
      });

      if (mounted) {
        Provider.of<DocumentProvider>(context, listen: false).setError(e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Document Viewer'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          if (_isProcessing)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _processDocument,
              tooltip: 'Re-process document',
            ),
        ],
      ),
      floatingActionButton: Consumer<DocumentProvider>(
        builder: (context, provider, child) {
          // Only show Next button if document is successfully processed
          final isCompleted = provider.currentDocument?.status == CAEDocumentStatus.completed;
          
          if (!isCompleted || _isProcessing) {
            return const SizedBox.shrink();
          }
          
          return FloatingActionButton.extended(
            onPressed: () {
              // Pass both certificate ID and extracted data directly
              final certificateId = provider.currentDocument?.certificateId;
              final extractedData = provider.currentDocument?.extractedData;
              
              // Debug logging
              debugPrint('🚀 Navigating to ResultsTableScreen');
              debugPrint('   Certificate ID: $certificateId');
              debugPrint('   Has extracted data: ${extractedData != null}');
              if (extractedData != null) {
                debugPrint('   Data keys: ${extractedData.keys.toList()}');
                debugPrint('   Data is empty: ${extractedData.isEmpty}');
                debugPrint('   Matricula: ${extractedData['matricula']}');
              }
              
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ResultsTableScreen(
                    certificateId: certificateId,
                    initialData: extractedData, // Pass the data directly
                  ),
                ),
              );
            },
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.arrow_forward),
            label: const Text('Next'),
          );
        },
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: Consumer<DocumentProvider>(
        builder: (context, provider, child) {
          if (_errorMessage != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.red[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Processing Error',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _processDocument,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              // Processing status banner
              if (_isProcessing)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  color: Colors.orange[100],
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Processing document with Google Document AI...',
                        style: TextStyle(color: Colors.orange[900]),
                      ),
                    ],
                  ),
                ),

              // Success banner
              if (provider.currentDocument?.status == CAEDocumentStatus.completed)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  color: Colors.green[100],
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle, color: Colors.green[900], size: 20),
                      const SizedBox(width: 12),
                      Text(
                        'Document processed successfully!',
                        style: TextStyle(
                          color: Colors.green[900],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

              // PDF Viewer
              Expanded(
                child: PDFViewer(
                  pdfBytes: widget.pdfBytes,
                  entities: provider.currentDocument?.entities ?? [],
                ),
              ),
            ],
          );
        },
      ),
    );
  }


}
