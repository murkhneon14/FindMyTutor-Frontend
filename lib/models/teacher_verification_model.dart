class TeacherVerificationDocument {
  final String type;
  final String fileName;
  final String contentType;
  final int sizeBytes;
  final DateTime uploadedAt;

  const TeacherVerificationDocument({
    required this.type,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
    required this.uploadedAt,
  });

  factory TeacherVerificationDocument.fromJson(Map<String, dynamic> json) =>
      TeacherVerificationDocument(
        type: json['type'] as String,
        fileName: json['fileName'] as String,
        contentType: json['contentType'] as String,
        sizeBytes: json['sizeBytes'] as int,
        uploadedAt: DateTime.parse(json['uploadedAt'] as String),
      );
}

class TeacherVerificationReview {
  final String status;
  final String note;
  final DateTime reviewedAt;

  const TeacherVerificationReview({
    required this.status,
    required this.note,
    required this.reviewedAt,
  });

  factory TeacherVerificationReview.fromJson(Map<String, dynamic> json) =>
      TeacherVerificationReview(
        status: json['status'] as String,
        note: json['note'] as String? ?? '',
        reviewedAt: DateTime.parse(json['reviewedAt'] as String),
      );
}

class TeacherVerification {
  final String status;
  final List<String> requiredDocumentTypes;
  final List<TeacherVerificationDocument> documents;
  final DateTime? submittedAt;
  final List<TeacherVerificationReview> reviewHistory;

  const TeacherVerification({
    required this.status,
    required this.requiredDocumentTypes,
    required this.documents,
    this.submittedAt,
    required this.reviewHistory,
  });

  factory TeacherVerification.fromJson(Map<String, dynamic> json) =>
      TeacherVerification(
        status: json['status'] as String,
        requiredDocumentTypes: (json['requiredDocumentTypes'] as List<dynamic>)
            .map((e) => e as String)
            .toList(),
        documents: (json['documents'] as List<dynamic>)
            .map((e) =>
                TeacherVerificationDocument.fromJson(e as Map<String, dynamic>))
            .toList(),
        submittedAt: json['submittedAt'] != null
            ? DateTime.tryParse(json['submittedAt'] as String)
            : null,
        reviewHistory: (json['reviewHistory'] as List<dynamic>)
            .map((e) =>
                TeacherVerificationReview.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  bool get isEditable =>
      status == 'draft' ||
      status == 'not_submitted' ||
      status == 'changes_requested' ||
      status == 'rejected';

  bool get canSubmit => isEditable;
}
