enum ReportStatus { draft, approved, sent }

class Medication {
  const Medication({
    required this.name,
    required this.dosage,
    required this.duration,
  });

  final String name;
  final String dosage;
  final String duration;
}

class TreatmentPlan {
  TreatmentPlan({
    this.summary,
    List<Medication>? medications,
    this.followUp,
    this.instructions,
  }) : medications = medications ?? [];

  String? summary;
  List<Medication> medications;
  String? followUp;
  String? instructions;
}

class MedicalReport {
  MedicalReport({
    required this.id,
    required this.patientId,
    this.examId,
    required this.status,
    required this.createdAt,
    required this.diagnosis,
    this.clinicalNotes,
    required this.treatmentPlan,
    required this.aiReviewSummary,
    this.approvedBy,
    this.approvedAt,
    this.reportNumber = '',
  });

  final String id;
  final String reportNumber;
  final String patientId;
  String? examId;
  ReportStatus status;
  String createdAt;
  String diagnosis;
  String? clinicalNotes;
  TreatmentPlan treatmentPlan;
  String aiReviewSummary;
  String? approvedBy;
  String? approvedAt;
}
