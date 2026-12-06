import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saleem_app/app/di/injection.dart';
import 'package:saleem_app/app/router/app_router.dart';
import 'package:saleem_app/core/errors/result.dart';
import 'package:saleem_app/core/firebase/firestore_backend.dart';
import 'package:saleem_app/features/administration/domain/entities/system_user.dart';
import 'package:saleem_app/features/administration/domain/repositories/admin_repository.dart';
import 'package:saleem_app/features/administration/presentation/pages/users_page.dart';
import 'package:saleem_app/features/authentication/domain/entities/auth_account_status.dart';
import 'package:saleem_app/features/authentication/domain/entities/auth_snapshot.dart';
import 'package:saleem_app/features/authentication/domain/entities/session_user.dart';
import 'package:saleem_app/features/authentication/domain/entities/sign_up_result.dart';
import 'package:saleem_app/features/authentication/domain/entities/user_role.dart';
import 'package:saleem_app/features/authentication/domain/repositories/auth_repository.dart';
import 'package:saleem_app/features/examinations/domain/entities/examination.dart';
import 'package:saleem_app/features/examinations/domain/repositories/examination_repository.dart';
import 'package:saleem_app/features/medical_reports/domain/entities/medical_report.dart';
import 'package:saleem_app/features/medical_reports/domain/repositories/report_repository.dart';
import 'package:saleem_app/features/notifications/domain/entities/app_notification.dart';
import 'package:saleem_app/features/notifications/domain/repositories/notification_repository.dart';
import 'package:saleem_app/features/patients/domain/entities/patient.dart';
import 'package:saleem_app/features/patients/domain/repositories/patient_repository.dart';
import 'package:saleem_app/features/patients/presentation/pages/patients_page.dart';
import 'package:saleem_app/features/radiology/presentation/pages/mri_viewer_page.dart';
import 'package:saleem_app/features/ai_analysis/domain/entities/ai_result.dart';
import 'package:saleem_app/features/ai_analysis/domain/repositories/ai_analysis_repository.dart';

class _CountingPatientRepo implements PatientRepository {
  int getPatientsCalls = 0;
  int getByIdCalls = 0;

  static final _patient = Patient(
    id: 'pat-1',
    mrn: 'SLM-2026-000001',
    name: 'نور السيد',
    dob: '1990-01-01',
    age: 36,
    gender: 'أنثى',
    phone: '0500000001',
    registeredBy: 'reception',
    registeredDate: '2026-11-01',
  );

  @override
  Future<List<Patient>> getPatients() async {
    getPatientsCalls++;
    return [_patient];
  }

  @override
  Future<Patient?> getById(String id) async {
    getByIdCalls++;
    return id == _patient.id ? _patient : null;
  }

  @override
  Future<Result<void>> assignDoctor({
    required String patientId,
    required String doctorId,
  }) async => const Success(null);

  @override
  Future<Result<String>> ensurePatientAccount({
    required String patientId,
    required String email,
    String? fullName,
  }) async => const Success('uid-1');

  @override
  Future<String?> getAssignedDoctor(String patientId) async => null;

  @override
  Future<List<DoctorOption>> getDoctors() async => const [];

  @override
  Future<Result<Patient>> register({
    required String name,
    required String dob,
    required String gender,
    required String phone,
    String? email,
    required String registeredBy,
  }) async => Success(_patient);

  @override
  Future<Result<Patient>> updateBasic(Patient patient) async =>
      Success(patient);
}

class _CountingExamRepo implements ExaminationRepository {
  int getByIdCalls = 0;
  int getAllCalls = 0;
  int signedUrlCalls = 0;

  static final _exam = Examination(
    id: 'exam-1',
    patientId: 'pat-1',
    examNumber: 'EX-2026-000001',
    type: 'رنين الدماغ',
    date: '2026-11-15',
    status: ExamStatus.uploaded,
    technician: 'الأشعة',
  );

  @override
  Future<Examination?> getById(String id) async {
    getByIdCalls++;
    return id == _exam.id ? _exam : null;
  }

  @override
  Future<List<Examination>> getAll() async {
    getAllCalls++;
    return [_exam];
  }

  @override
  Future<List<Examination>> getForPatient(String patientId) async => [_exam];

  @override
  Future<String?> signedUrl(String storagePath) async {
    signedUrlCalls++;
    return null;
  }

  @override
  Future<Result<Examination>> attachMri({
    required String examId,
    required MriFileInfo file,
  }) async => Success(_exam);

  @override
  Future<Result<Examination>> register({
    required String patientId,
    required String type,
    required String date,
    required String technician,
    String? notes,
  }) async => Success(_exam);

  @override
  Future<void> update(Examination exam) async {}
}

class _CountingAdminRepo implements AdminRepository {
  int getUsersCalls = 0;
  int getAuditCalls = 0;

  @override
  Future<List<SystemUser>> getUsers() async {
    getUsersCalls++;
    return [
      SystemUser(
        id: 'u1',
        name: 'أحمد',
        role: UserRole.doctor,
        status: 'active',
        lastLogin: '2026-11-01',
        email: 'doc@saleem.demo',
      ),
    ];
  }

  @override
  Future<List<AuditLog>> getAuditLogs() async {
    getAuditCalls++;
    return const [];
  }

  @override
  Future<void> addLog(AuditLog log) async {}

  @override
  Future<Result<SystemUser>> addUser({
    required String name,
    required UserRole role,
    required String phone,
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<Result<void>> deleteUser(String userId) async => const Success(null);

  @override
  Future<Result<SystemUser>> toggleStatus(String userId) async =>
      throw UnimplementedError();

  @override
  Future<Result<SystemUser>> updateUser({
    required String userId,
    required String name,
    required UserRole role,
    required String email,
    String? newPassword,
  }) async => throw UnimplementedError();
}

class _CountingNotificationRepo implements NotificationRepository {
  int unreadCalls = 0;
  int getMineCalls = 0;
  final List<AppNotification> _items = [
    const AppNotification(
      id: 'n1',
      title: 'تنبيه',
      body: 'اختبار',
      type: 'INFO',
      createdAt: '2026-11-20',
      isRead: false,
    ),
  ];

  @override
  Future<List<AppNotification>> getMine() async {
    getMineCalls++;
    return List<AppNotification>.from(_items);
  }

  @override
  Future<void> markRead(String id) async {
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].id == id) {
        _items[i] = AppNotification(
          id: _items[i].id,
          title: _items[i].title,
          body: _items[i].body,
          type: _items[i].type,
          createdAt: _items[i].createdAt,
          isRead: true,
        );
      }
    }
  }

  @override
  Future<int> unreadCount() async {
    unreadCalls++;
    return _items.where((e) => !e.isRead).length;
  }
}

class _CountingAiRepo implements AiAnalysisRepository {
  @override
  Future<AiResult?> getById(String id) async => null;

  @override
  Future<List<AiResult>> getJobs() async => const [];

  @override
  Future<Result<AiResult>> saveReview({
    required String jobId,
    required ReviewDecision decision,
    required String comment,
    required String reviewedBy,
  }) async => throw UnimplementedError();

  @override
  Future<Result<AiResult>> startJob(String examId) async =>
      throw UnimplementedError();

  @override
  Future<Result<AiResult>> predictLive({
    required String examId,
    Uint8List? imageBytes,
    String? imageName,
    int? age,
    String? sex,
  }) async => throw UnimplementedError();
}

class _CountingReportRepo implements ReportRepository {
  @override
  Future<Result<MedicalReport>> approve({
    required String reportId,
    required String approvedBy,
  }) async => throw UnimplementedError();

  @override
  Future<Result<MedicalReport>> createDraft(MedicalReport report) async =>
      throw UnimplementedError();

  @override
  Future<Result<void>> deliver(
    String reportId, {
    String channel = 'PORTAL',
  }) async => const Success(null);

  @override
  Future<List<MedicalReport>> getAll() async => const [];

  @override
  Future<MedicalReport?> getById(String id) async => null;

  @override
  Future<List<MedicalReport>> getDeliveredReports(String patientId) async =>
      const [];

  @override
  Future<Result<List<Map<String, dynamic>>>> getDeliveries(
    String patientId,
  ) async => const Success([]);

  @override
  Future<void> markViewed(String deliveryId) async {}

  @override
  Future<Result<String>> saveDiagnosis({
    required String examId,
    required String assessment,
    required String diagnosis,
  }) async => const Success('d1');

  @override
  Future<Result<String>> saveTreatmentPlan({
    required String examId,
    required String summary,
    String? followUp,
    List<Map<String, dynamic>> items = const [],
  }) async => const Success('p1');
}

class _StubAuthRepo implements AuthRepository {
  static const _admin = SessionUser(
    username: 'admin',
    name: 'Admin',
    role: UserRole.admin,
    initials: 'A',
  );

  @override
  String? get currentAuthEmail => 'admin@saleem.demo';

  @override
  Future<SessionUser?> currentUser() async => _admin;

  @override
  Future<Result<AuthAccountStatus?>> findAuthAccount(String email) async =>
      const Success(null);

  @override
  Future<Result<bool>> isEmailVerified({bool refresh = true}) async =>
      const Success(true);

  @override
  Future<Result<SessionUser>> login({
    required String username,
    required String password,
    UserRole? preferredRole,
  }) async => const Success(_admin);

  @override
  Future<void> logout() async {}

  @override
  Future<Result<void>> requestPasswordReset(String identifier) async =>
      const Success(null);

  @override
  Future<Result<void>> resendVerification(String email) async =>
      const Success(null);

  @override
  Future<Result<void>> resetPassword({
    required String code,
    required String newPassword,
  }) async => const Success(null);

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async => const Success(null);

  @override
  Future<Result<SignUpResult>> signUp({
    required String email,
    required String password,
    String? fullName,
    bool reuseExistingWithSamePassword = false,
  }) async => Success(SignUpResult(email: email, needsVerification: true));

  @override
  Stream<AuthSnapshot> watchAuthState() async* {
    yield const AuthSnapshot(user: _admin);
  }
}

void main() {
  group('FirestoreCache behavior', () {
    test('reuses cached value without calling loader again', () async {
      final cache = FirestoreCache();
      var loads = 0;

      final first = await cache.getOrFetch<List<String>>(
        'patients:list',
        () async {
          loads++;
          return ['p1', 'p2'];
        },
        tags: const [CacheTags.patients],
        uid: 'user-1',
      );
      final second = await cache.getOrFetch<List<String>>(
        'patients:list',
        () async {
          loads++;
          return ['p3'];
        },
        tags: const [CacheTags.patients],
        uid: 'user-1',
      );

      expect(loads, 1);
      expect(first, ['p1', 'p2']);
      expect(second, ['p1', 'p2']);
    });

    test('deduplicates concurrent in-flight requests into one load', () async {
      final cache = FirestoreCache();
      final completer = Completer<String>();
      var loads = 0;

      Future<String> loader() {
        loads++;
        return completer.future;
      }

      final f1 = cache.getOrFetch<String>(
        'roles:u1',
        loader,
        tags: const [CacheTags.roles],
        uid: 'u1',
      );
      final f2 = cache.getOrFetch<String>(
        'roles:u1',
        loader,
        tags: const [CacheTags.roles],
        uid: 'u1',
      );
      final f3 = cache.getOrFetch<String>(
        'roles:u1',
        loader,
        tags: const [CacheTags.roles],
        uid: 'u1',
      );

      completer.complete('ADMIN');
      final results = await Future.wait([f1, f2, f3]);

      expect(loads, 1);
      expect(results, ['ADMIN', 'ADMIN', 'ADMIN']);
    });

    test('targeted tag invalidation preserves unrelated domains', () async {
      final cache = FirestoreCache();
      var patientLoads = 0;
      var reportLoads = 0;

      await cache.getOrFetch<int>(
        'patients:list',
        () async => ++patientLoads,
        tags: const [CacheTags.patients],
        uid: 'u1',
      );
      await cache.getOrFetch<int>(
        'reports:list',
        () async => ++reportLoads,
        tags: const [CacheTags.reports],
        uid: 'u1',
      );

      cache.invalidateTags(const [CacheTags.patients]);

      final p = await cache.getOrFetch<int>(
        'patients:list',
        () async => ++patientLoads,
        tags: const [CacheTags.patients],
        uid: 'u1',
      );
      final r = await cache.getOrFetch<int>(
        'reports:list',
        () async => ++reportLoads,
        tags: const [CacheTags.reports],
        uid: 'u1',
      );

      expect(patientLoads, 2);
      expect(reportLoads, 1);
      expect(p, 2);
      expect(r, 1);
    });

    test('invalidation during in-flight fetch prevents stale write', () async {
      final cache = FirestoreCache();
      final completer = Completer<String>();
      var loads = 0;

      final pending = cache.getOrFetch<String>(
        'patients:list',
        () {
          loads++;
          return completer.future;
        },
        tags: const [CacheTags.patients],
        uid: 'u1',
      );

      cache.invalidateTags(const [CacheTags.patients]);
      completer.complete('stale');
      await pending;

      final fresh = await cache.getOrFetch<String>(
        'patients:list',
        () async {
          loads++;
          return 'fresh';
        },
        tags: const [CacheTags.patients],
        uid: 'u1',
      );

      expect(loads, 2);
      expect(fresh, 'fresh');
    });

    test('user change and clear purge cached medical data', () async {
      final cache = FirestoreCache();
      var loads = 0;

      await cache.getOrFetch<String>(
        'patients:list',
        () async {
          loads++;
          return 'user-a-patients';
        },
        tags: const [CacheTags.patients],
        uid: 'user-a',
      );

      final userB = await cache.getOrFetch<String>(
        'patients:list',
        () async {
          loads++;
          return 'user-b-patients';
        },
        tags: const [CacheTags.patients],
        uid: 'user-b',
      );

      expect(loads, 2);
      expect(userB, 'user-b-patients');

      cache.clear();
      expect(cache.getIfValid<String>('patients:list', uid: 'user-b'), isNull);
    });

    test('expired TTL triggers reload', () async {
      final cache = FirestoreCache();
      var loads = 0;

      await cache.getOrFetch<int>(
        'short',
        () async => ++loads,
        tags: const [CacheTags.notifications],
        ttl: Duration.zero,
        uid: 'u1',
      );
      final second = await cache.getOrFetch<int>(
        'short',
        () async => ++loads,
        tags: const [CacheTags.notifications],
        ttl: const Duration(minutes: 1),
        uid: 'u1',
      );

      expect(loads, 2);
      expect(second, 2);
    });
  });

  group('Screen rebuilds do not repeat Firebase reads', () {
    testWidgets('PatientsPage search and filter reuse loaded data', (
      tester,
    ) async {
      final patientRepo = _CountingPatientRepo();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
            patientRepositoryProvider.overrideWithValue(patientRepo),
          ],
          child: const MaterialApp(home: PatientsPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(patientRepo.getPatientsCalls, 1);

      await tester.enterText(find.byType(TextField), 'نور');
      await tester.pump();
      await tester.tap(find.text('معتمد'));
      await tester.pump();

      expect(patientRepo.getPatientsCalls, 1);
    });

    testWidgets('UsersPage role filter reuses loaded users', (tester) async {
      final adminRepo = _CountingAdminRepo();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
            adminRepositoryProvider.overrideWithValue(adminRepo),
          ],
          child: const MaterialApp(home: UsersPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(adminRepo.getUsersCalls, 1);

      await tester.tap(find.text('الأطباء'));
      await tester.pump();
      await tester.tap(find.text('الكل'));
      await tester.pump();

      expect(adminRepo.getUsersCalls, 1);
    });

    testWidgets('MriViewerPage zoom and overlay toggles do not re-fetch', (
      tester,
    ) async {
      final examRepo = _CountingExamRepo();
      final patientRepo = _CountingPatientRepo();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
            examinationRepositoryProvider.overrideWithValue(examRepo),
            patientRepositoryProvider.overrideWithValue(patientRepo),
          ],
          child: const MaterialApp(home: MriViewerPage(examId: 'exam-1')),
        ),
      );
      await tester.pumpAndSettle();

      expect(examRepo.getByIdCalls, 1);
      expect(patientRepo.getByIdCalls, 1);
      expect(patientRepo.getPatientsCalls, 0);

      await tester.scrollUntilVisible(
        find.byType(Slider),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Slider), const Offset(80, 0));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.byType(SwitchListTile),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();

      expect(examRepo.getByIdCalls, 1);
      expect(patientRepo.getByIdCalls, 1);
      expect(patientRepo.getPatientsCalls, 0);
    });

    testWidgets('AppShell navigation does not re-query unread notifications', (
      tester,
    ) async {
      final notifRepo = _CountingNotificationRepo();
      final patientRepo = _CountingPatientRepo();
      final examRepo = _CountingExamRepo();
      final adminRepo = _CountingAdminRepo();
      final aiRepo = _CountingAiRepo();
      final reportRepo = _CountingReportRepo();

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
          notificationRepositoryProvider.overrideWithValue(notifRepo),
          patientRepositoryProvider.overrideWithValue(patientRepo),
          examinationRepositoryProvider.overrideWithValue(examRepo),
          adminRepositoryProvider.overrideWithValue(adminRepo),
          aiAnalysisRepositoryProvider.overrideWithValue(aiRepo),
          reportRepositoryProvider.overrideWithValue(reportRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: container.read(appRouterProvider),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final callsAfterStart = notifRepo.unreadCalls;
      expect(callsAfterStart, 1);

      container.read(appRouterProvider).go('/app/patients');
      await tester.pumpAndSettle();
      container.read(appRouterProvider).go('/app/users');
      await tester.pumpAndSettle();
      container.read(appRouterProvider).go('/app');
      await tester.pumpAndSettle();

      expect(notifRepo.unreadCalls, callsAfterStart);
    });
  });
}
