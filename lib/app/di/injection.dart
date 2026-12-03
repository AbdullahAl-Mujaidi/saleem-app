import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/administration/data/repositories/admin_repository_impl.dart';
import '../../features/administration/domain/repositories/admin_repository.dart';
import '../../features/ai_analysis/data/repositories/ai_analysis_repository_impl.dart';
import '../../features/ai_analysis/domain/repositories/ai_analysis_repository.dart';
import '../../features/authentication/data/repositories/auth_repository_impl.dart';
import '../../features/authentication/domain/repositories/auth_repository.dart';
import '../../features/authentication/domain/usecases/login_usecase.dart';
import '../../features/examinations/data/repositories/examination_repository_impl.dart';
import '../../features/examinations/domain/repositories/examination_repository.dart';
import '../../features/medical_reports/data/repositories/report_repository_impl.dart';
import '../../features/medical_reports/domain/repositories/report_repository.dart';
import '../../features/notifications/data/repositories/notification_repository_impl.dart';
import '../../features/notifications/domain/repositories/notification_repository.dart';
import '../../features/patients/data/repositories/patient_repository_impl.dart';
import '../../features/patients/domain/repositories/patient_repository.dart';

/// Every repository obtains Firebase Auth / Cloud Firestore through
/// [core/firebase/firestore_backend.dart]; no mock database is wired into the app.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(ref),
);

final patientRepositoryProvider = Provider<PatientRepository>(
  (ref) => PatientRepositoryImpl(ref),
);

final examinationRepositoryProvider = Provider<ExaminationRepository>(
  (ref) => ExaminationRepositoryImpl(ref),
);

final aiAnalysisRepositoryProvider = Provider<AiAnalysisRepository>(
  (ref) => AiAnalysisRepositoryImpl(ref),
);

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => ReportRepositoryImpl(ref),
);

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepositoryImpl(ref),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepositoryImpl(ref),
);

final loginUseCaseProvider = Provider<LoginUseCase>(
  (ref) => LoginUseCase(ref.watch(authRepositoryProvider)),
);
