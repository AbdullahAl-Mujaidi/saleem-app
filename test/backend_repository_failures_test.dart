import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saleem_app/core/errors/auth_messages.dart';
import 'package:saleem_app/core/errors/failures.dart';
import 'package:saleem_app/core/errors/result.dart';
import 'package:saleem_app/core/firebase/firestore_backend.dart';
import 'package:saleem_app/features/ai_analysis/data/repositories/ai_analysis_repository_impl.dart';
import 'package:saleem_app/features/ai_analysis/domain/entities/ai_result.dart';
import 'package:saleem_app/features/examinations/data/repositories/examination_repository_impl.dart';
import 'package:saleem_app/features/medical_reports/data/repositories/report_repository_impl.dart';
import 'package:saleem_app/features/patients/data/repositories/patient_repository_impl.dart';

// Repositories take a Riverpod Ref instead of an in-memory DemoDatabase.
// Providers give each test a real Ref without needing Firebase to be initialized.
final patientRepositoryProvider = Provider((ref) => PatientRepositoryImpl(ref));
final examinationRepositoryProvider =
    Provider((ref) => ExaminationRepositoryImpl(ref));
final aiRepositoryProvider = Provider((ref) => AiAnalysisRepositoryImpl(ref));
final reportRepositoryProvider = Provider((ref) => ReportRepositoryImpl(ref));

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        firestoreProvider.overrideWithValue(null),
        firebaseAuthProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
  });

  test('patient registration fails safely when Firebase is not configured',
      () async {
    final repo = container.read(patientRepositoryProvider);

    final result = await repo.register(
      name: 'مريض تجريبي',
      dob: '1990-01-01',
      gender: 'ذكر',
      phone: '0500000000',
      registeredBy: 'test',
    );

    expect(result, isA<Err>());
    final failure = (result as Err).failure;
    expect(failure, isA<ValidationFailure>());
    expect(failure.message, AuthMessages.notConfigured);
  });

  test('patient reads return empty results when Firebase is not configured',
      () async {
    final repo = container.read(patientRepositoryProvider);

    expect(await repo.getPatients(), isEmpty);
    expect(await repo.getById('missing-id'), isNull);
  });

  test('examination operations fail safely when Firebase is not configured',
      () async {
    final repo = container.read(examinationRepositoryProvider);

    final result = await repo.register(
      patientId: 'patient-id',
      type: 'MRI_BRAIN',
      date: '2024-01-01',
      technician: 'test',
    );

    expect(result, isA<Err>());
    expect((result as Err).failure, isA<ValidationFailure>());
    expect(await repo.signedUrl('missing/path.dcm'), isNull);
  });

  test('AI review fails safely when Firebase is not configured', () async {
    final repo = container.read(aiRepositoryProvider);

    final result = await repo.saveReview(
      jobId: 'AI-JOB-0034',
      decision: ReviewDecision.rejected,
      comment: '',
      reviewedBy: 'doctor',
    );

    expect(result, isA<Err>());
    final failure = (result as Err).failure;
    expect(failure, isA<ValidationFailure>());
    expect(failure.message, AuthMessages.notConfigured);
    expect(await repo.getJobs(), isEmpty);
  });

  test('report approval and delivery fail safely when Firebase is not configured',
      () async {
    final repo = container.read(reportRepositoryProvider);

    final approved = await repo.approve(
      reportId: 'RPT-2024-0031',
      approvedBy: 'doctor',
    );
    final delivered = await repo.deliver('RPT-2024-0031');

    expect(approved, isA<Err>());
    expect((approved as Err).failure, isA<ValidationFailure>());
    expect(delivered, isA<Err>());
    expect((delivered as Err).failure, isA<ValidationFailure>());

    final deliveries = await repo.getDeliveries('patient-id');
    expect(deliveries, isA<Success>());
    expect((deliveries as Success).value, isEmpty);
    expect(await repo.getDeliveredReports('patient-id'), isEmpty);
  });
}
