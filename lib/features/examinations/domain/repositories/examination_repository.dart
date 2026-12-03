import '../../../../core/errors/result.dart';
import '../entities/examination.dart';

abstract class ExaminationRepository {
  Future<List<Examination>> getAll();
  Future<Examination?> getById(String id);
  Future<List<Examination>> getForPatient(String patientId);
  Future<Result<Examination>> register({
    required String patientId,
    required String type,
    required String date,
    required String technician,
    String? notes,
  });
  Future<Result<Examination>> attachMri({
    required String examId,
    required MriFileInfo file,
  });
  Future<void> update(Examination exam);

  /// Five-minute signed URL for an authorised MRI object, or null when the
  /// user is not allowed to see it. Never returns a permanent public link.
  Future<String?> signedUrl(String storagePath);
}
