class LastExamSummary {
  const LastExamSummary({
    required this.date,
    required this.type,
    required this.status,
  });

  final String date;
  final String type;
  final String status;
}

class DoctorOption {
  const DoctorOption({required this.id, required this.name});

  final String id;
  final String name;
}

class Patient {
  Patient({
    required this.id,
    required this.mrn,
    required this.name,
    required this.dob,
    required this.age,
    required this.gender,
    required this.phone,
    this.email,
    this.userId,
    required this.registeredBy,
    required this.registeredDate,
    List<String>? examinations,
    this.lastExam,
  }) : examinations = examinations ?? [];

  final String id;
  final String mrn;
  String name;
  String dob;
  int age;
  String gender;
  String phone;
  String? email;

  /// Set when the patient has a portal login linked through patients.user_id.
  String? userId;
  final String registeredBy;
  final String registeredDate;
  List<String> examinations;
  LastExamSummary? lastExam;
}
