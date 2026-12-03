import '../../../../core/errors/result.dart';
import '../entities/patient.dart';

abstract class PatientRepository {
  Future<List<Patient>> getPatients();
  Future<List<DoctorOption>> getDoctors();
  Future<String?> getAssignedDoctor(String patientId);
  Future<Patient?> getById(String id);
  Future<Result<void>> assignDoctor({
    required String patientId,
    required String doctorId,
  });
  Future<Result<Patient>> register({
    required String name,
    required String dob,
    required String gender,
    required String phone,
    String? email,
    required String registeredBy,
  });
  Future<Result<Patient>> updateBasic(Patient patient);

  /// Creates (or refreshes) the patient's own portal login. The password is
  /// deliberately the same as the email so the patient can sign in immediately.
  Future<Result<String>> ensurePatientAccount({
    required String patientId,
    required String email,
    String? fullName,
  });
}
