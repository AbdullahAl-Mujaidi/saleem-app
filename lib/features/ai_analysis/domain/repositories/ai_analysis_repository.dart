import '../../../../core/errors/result.dart';
import '../entities/ai_result.dart';

/// Boundary for the SALEEM brain-MRI service. Results are written only by
/// that service through sa_store_ai_result; this client can observe them.
abstract class AiAnalysisRepository {
  Future<List<AiResult>> getJobs();
  Future<AiResult?> getById(String id);
  Future<Result<AiResult>> startJob(String examId);
  Future<Result<AiResult>> saveReview({
    required String jobId,
    required ReviewDecision decision,
    required String comment,
    required String reviewedBy,
  });
}
