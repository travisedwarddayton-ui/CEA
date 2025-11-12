import 'package:flutter/foundation.dart';
import 'package:grecert_cae_processor/models/cae_document.dart';

class DocumentProvider extends ChangeNotifier {
  CAEDocument? _currentDocument;
  bool _isProcessing = false;
  String? _errorMessage;
  
  CAEDocument? get currentDocument => _currentDocument;
  bool get isProcessing => _isProcessing;
  String? get errorMessage => _errorMessage;
  
  void setCurrentDocument(CAEDocument document) {
    _currentDocument = document;
    _errorMessage = null;
    notifyListeners();
  }
  
  void setProcessing(bool processing) {
    _isProcessing = processing;
    notifyListeners();
  }
  
  void setError(String error) {
    _errorMessage = error;
    _isProcessing = false;
    notifyListeners();
  }
  
  void updateDocumentStatus(CAEDocumentStatus status) {
    if (_currentDocument != null) {
      _currentDocument = _currentDocument!.copyWith(status: status);
      notifyListeners();
    }
  }
  
  void setExtractedData(
    Map<String, dynamic> data, 
    List<EntityBox> entities, 
    {String? certificateId}
  ) {
    if (_currentDocument != null) {
      _currentDocument = _currentDocument!.copyWith(
        extractedData: data,
        entities: entities,
        status: CAEDocumentStatus.completed,
        certificateId: certificateId,
      );
      _isProcessing = false;
      notifyListeners();
    }
  }
  
  void clearDocument() {
    _currentDocument = null;
    _errorMessage = null;
    _isProcessing = false;
    notifyListeners();
  }
}
