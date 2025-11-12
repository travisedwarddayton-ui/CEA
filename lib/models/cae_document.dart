class CAEDocument {
  final String id;
  final String fileName;
  final String? filePath;
  final DateTime uploadedAt;
  final CAEDocumentStatus status;
  final Map<String, dynamic>? extractedData;
  final List<EntityBox>? entities;
  final String? certificateId; // Database certificate ID from backend
  
  CAEDocument({
    required this.id,
    required this.fileName,
    this.filePath,
    required this.uploadedAt,
    required this.status,
    this.extractedData,
    this.entities,
    this.certificateId,
  });
  
  CAEDocument copyWith({
    String? id,
    String? fileName,
    String? filePath,
    DateTime? uploadedAt,
    CAEDocumentStatus? status,
    Map<String, dynamic>? extractedData,
    List<EntityBox>? entities,
    String? certificateId,
  }) {
    return CAEDocument(
      id: id ?? this.id,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      status: status ?? this.status,
      extractedData: extractedData ?? this.extractedData,
      entities: entities ?? this.entities,
      certificateId: certificateId ?? this.certificateId,
    );
  }
}

enum CAEDocumentStatus {
  uploaded,
  processing,
  completed,
  error,
}

class EntityBox {
  final int page;
  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final String text;
  final double confidence;
  final String? type;
  
  EntityBox({
    required this.page,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.text,
    required this.confidence,
    this.type,
  });
  
  Map<String, dynamic> toJson() {
    return {
      'page': page,
      'x1': x1,
      'y1': y1,
      'x2': x2,
      'y2': y2,
      'text': text,
      'confidence': confidence,
      'type': type,
    };
  }
  
  factory EntityBox.fromJson(Map<String, dynamic> json) {
    return EntityBox(
      page: json['page'] as int,
      x1: (json['x1'] as num).toDouble(),
      y1: (json['y1'] as num).toDouble(),
      x2: (json['x2'] as num).toDouble(),
      y2: (json['y2'] as num).toDouble(),
      text: json['text'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      type: json['type'] as String?,
    );
  }
}
