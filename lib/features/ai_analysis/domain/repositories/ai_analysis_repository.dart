import 'dart:typed_data';

import '../../../../core/errors/result.dart';
import '../entities/ai_result.dart';

/// Boundary for the SALEEM brain-MRI service. Results are written only by
/// that service through sa_store_ai_result; this client can observe them.
abstract class AiAnalysisRepository {
  Future<List<AiResult>> getJobs();
  Future<AiResult?> getById(String id);
  Future<Result<AiResult>> startJob(String examId);

  /// Sends the examination's MRI to the live FastAPI `/predict` endpoint and
  /// returns an in-memory result for the existing result screen. This does not
  /// write to Firestore; [startJob] remains for the legacy Firestore queue.
  Future<Result<AiResult>> predictLive({
    required String examId,
    Uint8List? imageBytes,
    String? imageName,
    int? age,
    String? sex,
  });

  Future<Result<AiResult>> saveReview({
    required String jobId,
    required ReviewDecision decision,
    required String comment,
    required String reviewedBy,
  });
}
