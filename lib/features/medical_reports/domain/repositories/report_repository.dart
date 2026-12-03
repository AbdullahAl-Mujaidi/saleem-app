import '../../../../core/errors/result.dart';
import '../entities/medical_report.dart';

abstract class ReportRepository {
  Future<List<MedicalReport>> getAll();
  Future<MedicalReport?> getById(String id);
  Future<Result<String>> saveDiagnosis({
    required String examId,
    required String assessment,
    required String diagnosis,
  });
  Future<Result<String>> saveTreatmentPlan({
    required String examId,
    required String summary,
    String? followUp,
    List<Map<String, dynamic>> items = const [],
  });
  Future<Result<MedicalReport>> createDraft(MedicalReport report);
  Future<Result<MedicalReport>> approve({
    required String reportId,
    required String approvedBy,
  });
  Future<Result<void>> deliver(String reportId, {String channel = 'PORTAL'});
  Future<Result<List<Map<String, dynamic>>>> getDeliveries(String patientId);

  /// Reports that are actually available in this patient's portal, based on
  /// delivery rows rather than a broad report query.
  Future<List<MedicalReport>> getDeliveredReports(String patientId);
  Future<void> markViewed(String deliveryId);
}
