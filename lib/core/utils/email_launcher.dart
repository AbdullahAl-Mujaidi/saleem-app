import 'package:url_launcher/url_launcher.dart';

import '../../features/medical_reports/domain/entities/medical_report.dart';

/// Validates standard email addresses for client-side input checks.
bool isValidEmail(String value) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());

/// Builds a `mailto:` URI using percent-encoding (`%20` instead of `+`) so
/// Arabic and English subjects/bodies render cleanly in mobile email apps.
Uri buildMailtoUri({
  required String to,
  required String subject,
  required String body,
}) {
  final query = <String, String>{
    'subject': subject,
    'body': body,
  }.entries
      .map(
        (e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}',
      )
      .join('&');

  return Uri(
    scheme: 'mailto',
    path: to.trim(),
    query: query,
  );
}

/// Opens the device's default email app pre-filled with [to], [subject], and
/// [body]. The user only needs to review and press Send.
Future<bool> openEmailComposer({
  required String to,
  required String subject,
  required String body,
}) async {
  final address = to.trim();
  if (!isValidEmail(address)) return false;
  final uri = buildMailtoUri(to: address, subject: subject, body: body);
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    return false;
  }
}

/// Generates a pre-filled Arabic welcome message containing the account's
/// login email and password.
({String subject, String body}) buildAccountCredentialsEmail({
  required String recipientName,
  required String email,
  required String password,
  String? roleLabel,
}) {
  final name = recipientName.trim().isEmpty ? 'المستخدم الكريم' : recipientName.trim();
  final buffer = StringBuffer()
    ..writeln('مرحباً $name،')
    ..writeln()
    ..writeln('تم إنشاء حسابك في منصة سليم (SALEEM) بنجاح.')
    ..writeln();
  if (roleLabel != null && roleLabel.trim().isNotEmpty) {
    buffer.writeln('الدور: ${roleLabel.trim()}');
  }
  buffer
    ..writeln('البريد الإلكتروني: ${email.trim()}')
    ..writeln('كلمة المرور: $password')
    ..writeln()
    ..writeln(
      'ملاحظة: يرجى فتح رابط تفعيل البريد الإلكتروني المرسل إلى بريدك قبل تسجيل الدخول للمرة الأولى، كما يُنصح بتغيير كلمة المرور بعد الدخول.',
    )
    ..writeln()
    ..writeln('مع تحيات فريق سليم | SALEEM');

  return (
    subject: 'بيانات حسابك في منصة سليم | SALEEM',
    body: buffer.toString().trim(),
  );
}

/// Generates a pre-filled Arabic medical report & treatment plan email for a
/// patient's registered email address.
({String subject, String body}) buildMedicalReportEmail({
  required MedicalReport report,
  required String patientName,
  String? examType,
}) {
  final number = report.reportNumber.isNotEmpty ? report.reportNumber : report.id;
  final buffer = StringBuffer()
    ..writeln('مرحباً ${patientName.trim().isEmpty ? 'عزيزي المريض' : patientName.trim()}،')
    ..writeln()
    ..writeln('نرفق لكم تفاصيل التقرير الطبي والخطة العلاجية الخاصة بكم من منصة سليم (SALEEM):')
    ..writeln()
    ..writeln('رقم التقرير: $number');
  if (examType != null && examType.trim().isNotEmpty) {
    buffer.writeln('الفحص: ${examType.trim()}');
  }
  if (report.createdAt.trim().isNotEmpty) {
    buffer.writeln('التاريخ: ${report.createdAt.trim()}');
  }
  if (report.diagnosis.trim().isNotEmpty) {
    buffer
      ..writeln()
      ..writeln('التشخيص الطبي:')
      ..writeln(report.diagnosis.trim());
  }
  if (report.clinicalNotes != null && report.clinicalNotes!.trim().isNotEmpty) {
    buffer
      ..writeln()
      ..writeln('الملاحظات السريرية:')
      ..writeln(report.clinicalNotes!.trim());
  }
  if (report.treatmentPlan.summary != null &&
      report.treatmentPlan.summary!.trim().isNotEmpty) {
    buffer
      ..writeln()
      ..writeln('الخطة العلاجية:')
      ..writeln(report.treatmentPlan.summary!.trim());
  }
  if (report.treatmentPlan.medications.isNotEmpty) {
    buffer
      ..writeln()
      ..writeln('الأدوية:');
    for (final med in report.treatmentPlan.medications) {
      buffer.writeln('• ${med.name} — ${med.dosage} (${med.duration})');
    }
  }
  if (report.treatmentPlan.followUp != null &&
      report.treatmentPlan.followUp!.trim().isNotEmpty) {
    buffer
      ..writeln()
      ..writeln('المتابعة:')
      ..writeln(report.treatmentPlan.followUp!.trim());
  }
  if (report.treatmentPlan.instructions != null &&
      report.treatmentPlan.instructions!.trim().isNotEmpty) {
    buffer
      ..writeln()
      ..writeln('تعليمات المريض:')
      ..writeln(report.treatmentPlan.instructions!.trim());
  }
  buffer
    ..writeln()
    ..writeln('مع تمنياتنا لكم بالشفاء العاجل،')
    ..writeln('فريق سليم | SALEEM');

  return (
    subject: 'التقرير الطبي والخطة العلاجية ($number) - سليم | SALEEM',
    body: buffer.toString().trim(),
  );
}
