import '../../features/authentication/domain/entities/user_role.dart';

/// UI-level permission map matching the MVP. Backend enforcement is required
/// when a real API is integrated — hiding buttons is not security.
abstract final class RolePermissions {
  static bool canRegisterPatient(UserRole role) =>
      role == UserRole.receptionist || role == UserRole.admin;

  static bool canEditPatient(UserRole role) =>
      role == UserRole.receptionist || role == UserRole.admin;

  static bool canRegisterExam(UserRole role) =>
      role == UserRole.radiology || role == UserRole.admin;

  static bool canUploadMri(UserRole role) =>
      role == UserRole.radiology || role == UserRole.admin;

  static bool canRunAi(UserRole role) =>
      role == UserRole.radiology || role == UserRole.admin;

  static bool canReviewAi(UserRole role) => role == UserRole.doctor;

  static bool canDiagnose(UserRole role) => role == UserRole.doctor;

  static bool canApproveReport(UserRole role) => role == UserRole.doctor;

  static bool canManageUsers(UserRole role) => role == UserRole.admin;

  static bool canViewAudit(UserRole role) => role == UserRole.admin;

  static bool canAccessPatients(UserRole role) => role != UserRole.patient;

  static bool canWriteRadiologyReport(UserRole role) =>
      role == UserRole.radiologist;
}
