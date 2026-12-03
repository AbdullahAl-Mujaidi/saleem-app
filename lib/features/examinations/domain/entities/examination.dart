enum ExamStatus {
  pendingUpload,
  uploaded,
  processing,
  completed,
  failed,
  pendingReview,
  inReview,
  approved,
  sent,
}

class MriFileInfo {
  const MriFileInfo({
    required this.name,
    required this.sizeLabel,
    required this.typeLabel,
    this.localPath,
    this.bytes,
    this.storagePath,
    this.mimeType,
    this.imageUrl,
    this.publicId,
  });

  final String name;
  final String sizeLabel;
  final String typeLabel;
  final String? localPath;

  /// Raw bytes are only held in memory during an upload; they are never
  /// persisted in the database or written to application logs.
  final List<int>? bytes;
  final String? storagePath;

  /// Cloudinary `secure_url` for testing-phase image display.
  final String? imageUrl;

  /// Cloudinary `public_id`, stored as metadata in the existing file document.
  final String? publicId;
  final String? mimeType;
}

class Examination {
  Examination({
    required this.id,
    required this.patientId,
    required this.type,
    required this.date,
    required this.status,
    required this.technician,
    this.notes,
    this.mriFile,
    this.aiJobId,
    this.reportId,
    this.examNumber = '',
  });

  final String id;
  final String patientId;
  final String examNumber;
  String type;
  String date;
  ExamStatus status;
  String technician;
  String? notes;
  MriFileInfo? mriFile;
  String? aiJobId;
  String? reportId;
}

String examStatusLabelAr(ExamStatus status) {
  switch (status) {
    case ExamStatus.pendingUpload:
      return 'بانتظار الرفع';
    case ExamStatus.uploaded:
      return 'تم الرفع';
    case ExamStatus.processing:
      return 'قيد المعالجة';
    case ExamStatus.completed:
      return 'اكتمل تحليل الذكاء الاصطناعي';
    case ExamStatus.failed:
      return 'فشل';
    case ExamStatus.pendingReview:
      return 'بانتظار المراجعة';
    case ExamStatus.inReview:
      return 'قيد المراجعة';
    case ExamStatus.approved:
      return 'معتمد';
    case ExamStatus.sent:
      return 'تم إرسال التقرير';
  }
}

String examStatusKey(ExamStatus status) {
  switch (status) {
    case ExamStatus.pendingUpload:
      return 'pending_upload';
    case ExamStatus.uploaded:
      return 'uploaded';
    case ExamStatus.processing:
      return 'processing';
    case ExamStatus.completed:
      return 'completed';
    case ExamStatus.failed:
      return 'failed';
    case ExamStatus.pendingReview:
      return 'pending_review';
    case ExamStatus.inReview:
      return 'in_review';
    case ExamStatus.approved:
      return 'approved';
    case ExamStatus.sent:
      return 'sent';
  }
}

ExamStatus examStatusFromKey(String key) {
  switch (key) {
    case 'pending_upload':
      return ExamStatus.pendingUpload;
    case 'uploaded':
      return ExamStatus.uploaded;
    case 'processing':
      return ExamStatus.processing;
    case 'completed':
      return ExamStatus.completed;
    case 'failed':
      return ExamStatus.failed;
    case 'pending_review':
      return ExamStatus.pendingReview;
    case 'in_review':
      return ExamStatus.inReview;
    case 'approved':
      return ExamStatus.approved;
    case 'sent':
      return ExamStatus.sent;
    default:
      return ExamStatus.pendingUpload;
  }
}
