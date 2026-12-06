import 'mri_prediction.dart';

enum AiJobStatus { pending, processing, completed, failed }

enum ReviewDecision { accepted, acceptedWithNotes, rejected }

class AiFinding {
  const AiFinding({
    required this.label,
    required this.location,
    required this.dimensions,
    required this.confidence,
    required this.severity,
  });

  final String label;
  final String location;
  final String dimensions;
  final int confidence;
  final String severity;
}

class AiResult {
  AiResult({
    required this.id,
    required this.examId,
    required this.status,
    required this.model,
    this.processingTime,
    this.completedAt,
    this.confidence,
    List<AiFinding>? findings,
    this.summary,
    this.limitations,
    this.reviewDecision,
    this.reviewComment,
    this.reviewedBy,
    this.reviewedAt,
    this.livePrediction,
  }) : findings = findings ?? [];

  final String id;
  final String examId;
  AiJobStatus status;
  String model;
  String? processingTime;
  String? completedAt;
  int? confidence;
  List<AiFinding> findings;
  String? summary;
  String? limitations;
  ReviewDecision? reviewDecision;
  String? reviewComment;
  String? reviewedBy;
  String? reviewedAt;

  /// Present only for a prediction received directly from the live FastAPI
  /// service during this app session. Such a result is not persisted in
  /// Firestore and must not enter the Firestore doctor-review workflow.
  MriPrediction? livePrediction;

  bool get isLivePrediction => livePrediction != null;

  bool get isLowConfidence {
    if (livePrediction?.isRejected ?? false) return true;
    final limit = livePrediction?.threshold ?? 70;
    return confidence != null && confidence! < limit;
  }
}
