import 'dart:convert';
import 'dart:typed_data';
import 'dart:js' as js;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:grecert_cae_processor/models/cae_document.dart';
import 'dart:ui_web' as ui_web;
import 'dart:html' as html;

class PDFViewer extends StatefulWidget {
  final Uint8List pdfBytes;
  final List<EntityBox> entities;

  const PDFViewer({
    super.key,
    required this.pdfBytes,
    required this.entities,
  });

  @override
  State<PDFViewer> createState() => _PDFViewerState();
}

class _PDFViewerState extends State<PDFViewer> {
  String? _pdfDataUrl;
  bool _isLoading = true;
  String? _errorMessage;
  final int _currentPage = 1;
  final double _scale = 1.5;

  @override
  void initState() {
    super.initState();
    _loadPDF();
  }

  @override
  void didUpdateWidget(PDFViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entities != widget.entities) {
      // Re-render with new entities
      _renderCurrentPage();
    }
  }

  Future<void> _loadPDF() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      // Convert PDF bytes to data URL
      final base64Data = base64Encode(widget.pdfBytes);
      _pdfDataUrl = 'data:application/pdf;base64,$base64Data';

      // Wait for DOM to be ready
      await Future.delayed(const Duration(milliseconds: 500));

      // Load PDF with PDF.js
      _renderCurrentPage();

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading PDF: $e';
        _isLoading = false;
      });
    }
  }

  void _renderCurrentPage() {
    if (_pdfDataUrl == null) return;

    try {
      // Convert entities to JSON for JavaScript
      final entitiesJson = widget.entities.map((e) => e.toJson()).toList();

      // Call PDF.js helper to render page with bounding boxes
      js.context.callMethod('loadPdfWithBoxes', [
        'pdf-canvas',
        'pdf-overlay',
        _pdfDataUrl,
        _scale,
        js.JsObject.jsify(entitiesJson),
      ]);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error rendering PDF page: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading PDF...'),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      color: Colors.grey[300],
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              
              // PDF Canvas Container
              Container(
                width: 800,
                height: 1131,
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: _buildPDFCanvas(),
              ),
              
              const SizedBox(height: 20),
              
              // Page info and controls
              if (widget.entities.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 5,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: Colors.green[600],
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${widget.entities.length} fields detected',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800],
                        ),
                      ),
                    ],
                  ),
                ),
              
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPDFCanvas() {
    // Register canvas elements if not already registered
    try {
      // Register PDF canvas
      // ignore: undefined_prefixed_name
      ui_web.platformViewRegistry.registerViewFactory(
        'pdf-canvas-view',
        (int viewId) {
          final canvas = html.CanvasElement(width: 800, height: 1131);
          canvas.id = 'pdf-canvas';
          canvas.style.width = '100%';
          canvas.style.height = '100%';
          
          // Create container for both canvases
          final container = html.DivElement();
          container.style.position = 'relative';
          container.style.width = '800px';
          container.style.height = '1131px';
          container.append(canvas);
          
          // Create overlay canvas
          final overlayCanvas = html.CanvasElement(width: 800, height: 1131);
          overlayCanvas.id = 'pdf-overlay';
          overlayCanvas.style.position = 'absolute';
          overlayCanvas.style.top = '0';
          overlayCanvas.style.left = '0';
          overlayCanvas.style.width = '100%';
          overlayCanvas.style.height = '100%';
          overlayCanvas.style.pointerEvents = 'none';
          container.append(overlayCanvas);
          
          return container;
        },
      );
    } catch (e) {
      // Already registered
    }

    return const HtmlElementView(viewType: 'pdf-canvas-view');
  }
}
