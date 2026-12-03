import '../administration/domain/entities/system_user.dart';
import '../ai_analysis/domain/entities/ai_result.dart';
import '../authentication/domain/entities/session_user.dart';
import '../authentication/domain/entities/user_role.dart';
import '../examinations/domain/entities/examination.dart';
import '../medical_reports/domain/entities/medical_report.dart';
import '../patients/domain/entities/patient.dart';

/// In-memory clinic store used by demo repositories.
/// Replace with remote datasources without changing domain/presentation.
class DemoDatabase {
  DemoDatabase() {
    seed();
  }

  final Map<String, SessionUser> accounts = {};
  // Passwords are intentionally not stored here; this legacy in-memory class
  // is unused by the app and Firebase Auth remains the only login source.
  final List<Patient> patients = [];
  final Map<String, Examination> examinations = {};
  final Map<String, AiResult> aiResults = {};
  final Map<String, MedicalReport> reports = {};
  final List<SystemUser> users = [];
  final List<AuditLog> auditLogs = [];
  final Map<String, Map<String, String>> diagnosisDrafts = {};
  SessionUser? session;

  void seed() {
    accounts.addAll({
      'admin': const SessionUser(
        username: 'admin',
        name: 'د. محمد الرشيدي',
        role: UserRole.admin,
        initials: 'مر',
      ),
      'reception': const SessionUser(
        username: 'reception',
        name: 'سارة الفارسي',
        role: UserRole.receptionist,
        initials: 'سف',
      ),
      'radiology': const SessionUser(
        username: 'radiology',
        name: 'أحمد الزهراني',
        role: UserRole.radiology,
        initials: 'أز',
      ),
      'doctor': const SessionUser(
        username: 'doctor',
        name: 'د. خالد العتيبي',
        role: UserRole.doctor,
        initials: 'خع',
      ),
      'patient': const SessionUser(
        username: 'patient',
        name: 'نور السيد',
        role: UserRole.patient,
        initials: 'نس',
        linkedPatientId: 'PAT-2024-0011',
      ),
    });
    patients.addAll([
      Patient(
        id: 'PAT-2024-0011',
        mrn: 'MRN-110045',
        name: 'نور السيد',
        dob: '1988-04-12',
        age: 36,
        gender: 'أنثى',
        phone: '+966 50 123 4567',
        email: 'noor.sayed@email.com',
        registeredBy: 'سارة الفارسي',
        registeredDate: '2024-10-02',
        examinations: ['EX-2024-0031'],
        lastExam: const LastExamSummary(
          date: '2024-11-10',
          type: 'رنين الدماغ',
          status: 'approved',
        ),
      ),
      Patient(
        id: 'PAT-2024-0012',
        mrn: 'MRN-110046',
        name: 'طارق المنصوري',
        dob: '1975-09-20',
        age: 49,
        gender: 'ذكر',
        phone: '+966 55 987 6543',
        email: 'tariq.mansouri@email.com',
        registeredBy: 'سارة الفارسي',
        registeredDate: '2024-10-15',
        examinations: ['EX-2024-0032'],
        lastExam: const LastExamSummary(
          date: '2024-11-18',
          type: 'رنين الدماغ',
          status: 'processing',
        ),
      ),
      Patient(
        id: 'PAT-2024-0013',
        mrn: 'MRN-110047',
        name: 'فاطمة القاسمي',
        dob: '1992-01-30',
        age: 32,
        gender: 'أنثى',
        phone: '+966 54 456 7890',
        email: 'fatima.qasimi@email.com',
        registeredBy: 'سارة الفارسي',
        registeredDate: '2024-11-01',
        examinations: ['EX-2024-0033'],
        lastExam: const LastExamSummary(
          date: '2024-11-20',
          type: 'رنين الدماغ',
          status: 'pending_upload',
        ),
      ),
      Patient(
        id: 'PAT-2024-0014',
        mrn: 'MRN-110048',
        name: 'سعود الحمدان',
        dob: '1965-07-08',
        age: 59,
        gender: 'ذكر',
        phone: '+966 56 321 0987',
        email: 'saud.hamdan@email.com',
        registeredBy: 'سارة الفارسي',
        registeredDate: '2024-11-05',
        examinations: ['EX-2024-0034'],
        lastExam: const LastExamSummary(
          date: '2024-11-22',
          type: 'رنين الدماغ',
          status: 'pending_review',
        ),
      ),
      Patient(
        id: 'PAT-2024-0015',
        mrn: 'MRN-110049',
        name: 'ليلى الشمري',
        dob: '1998-11-14',
        age: 26,
        gender: 'أنثى',
        phone: '+966 58 654 3210',
        email: 'layla.shammari@email.com',
        registeredBy: 'سارة الفارسي',
        registeredDate: '2024-11-10',
      ),
    ]);

    examinations.addAll({
      'EX-2024-0031': Examination(
        id: 'EX-2024-0031',
        patientId: 'PAT-2024-0011',
        type: 'رنين الدماغ',
        date: '2024-11-10',
        status: ExamStatus.approved,
        technician: 'أحمد الزهراني',
        notes: 'أبلغ المريض عن صداع مستمر منذ 3 أسابيع.',
        mriFile: const MriFileInfo(
          name: 'brain_mri_noor.png',
          sizeLabel: '4.2 ميجابايت',
          typeLabel: 'PNG (تجريبي)',
        ),
        aiJobId: 'AI-JOB-0031',
        reportId: 'RPT-2024-0031',
      ),
      'EX-2024-0032': Examination(
        id: 'EX-2024-0032',
        patientId: 'PAT-2024-0012',
        type: 'رنين الدماغ',
        date: '2024-11-18',
        status: ExamStatus.processing,
        technician: 'أحمد الزهراني',
        notes: 'متابعة لتقييم الصداع النصفي.',
        mriFile: const MriFileInfo(
          name: 'brain_mri_tariq.png',
          sizeLabel: '3.8 ميجابايت',
          typeLabel: 'PNG (تجريبي)',
        ),
        aiJobId: 'AI-JOB-0032',
      ),
      'EX-2024-0033': Examination(
        id: 'EX-2024-0033',
        patientId: 'PAT-2024-0013',
        type: 'رنين الدماغ',
        date: '2024-11-20',
        status: ExamStatus.pendingUpload,
        technician: 'أحمد الزهراني',
        notes: 'فحص روتيني.',
      ),
      'EX-2024-0034': Examination(
        id: 'EX-2024-0034',
        patientId: 'PAT-2024-0014',
        type: 'رنين الدماغ',
        date: '2024-11-22',
        status: ExamStatus.pendingReview,
        technician: 'أحمد الزهراني',
        notes: 'نوبات دوخة متكررة.',
        mriFile: const MriFileInfo(
          name: 'brain_mri_saud.png',
          sizeLabel: '5.1 ميجابايت',
          typeLabel: 'PNG (تجريبي)',
        ),
        aiJobId: 'AI-JOB-0034',
      ),
    });

    aiResults.addAll({
      'AI-JOB-0031': AiResult(
        id: 'AI-JOB-0031',
        examId: 'EX-2024-0031',
        status: AiJobStatus.completed,
        model: 'SALEEM-BrainScan v2.3.1 (تجريبي)',
        processingTime: '47.2 ثانية',
        completedAt: '2024-11-10 14:35:22',
        confidence: 92,
        findings: const [
          AiFinding(
            label: 'المنطقة أ',
            location: 'الفص الصدغي الأيمن',
            dimensions: '8 مم × 6 مم',
            confidence: 92,
            severity: 'متوسط',
          ),
        ],
        summary: 'حدّد تحليل الذكاء الاصطناعي منطقة واحدة ذات أهمية في الفص الصدغي الأيمن. يتوافق النمط مع وجود شذوذ بؤري في الإشارة. يلزم مراجعة الطبيب لتفسير الأهمية السريرية.',
        limitations: 'تم تدريب هذا النموذج على مجموعات بيانات محددة من رنين الدماغ. يجب مراجعة النتائج من قِبل أخصائي أشعة أو طبيب أعصاب مؤهل قبل اتخاذ أي قرار سريري.',
        reviewDecision: ReviewDecision.accepted,
        reviewComment: 'نتائج الذكاء الاصطناعي تتوافق مع تقييمي السريري. لاحظت التغير في إشارة المنطقة الصدغية.',
        reviewedBy: 'د. خالد العتيبي',
        reviewedAt: '2024-11-11 09:14:00',
      ),
      'AI-JOB-0032': AiResult(
        id: 'AI-JOB-0032',
        examId: 'EX-2024-0032',
        status: AiJobStatus.processing,
        model: 'SALEEM-BrainScan v2.3.1 (تجريبي)',
      ),
      'AI-JOB-0034': AiResult(
        id: 'AI-JOB-0034',
        examId: 'EX-2024-0034',
        status: AiJobStatus.completed,
        model: 'SALEEM-BrainScan v2.3.1 (تجريبي)',
        processingTime: '52.8 ثانية',
        completedAt: '2024-11-22 11:20:05',
        confidence: 61,
        findings: const [
          AiFinding(
            label: 'المنطقة ب',
            location: 'الفص الجداري الأيسر',
            dimensions: '5 مم × 4 مم',
            confidence: 61,
            severity: 'منخفض',
          ),
        ],
        summary: 'نتيجة منخفضة الثقة في الفص الجداري الأيسر. لا تصل النتيجة إلى حد اليقين العالي. يُوصى بشدة بمراجعة الطبيب بشكل مفصل.',
        limitations: 'مستوى الثقة أقل من الحد الموصى به (70٪). تتطلب هذه النتيجة ربطاً سريرياً دقيقاً.',
      ),
    });

    reports['RPT-2024-0031'] = MedicalReport(
      id: 'RPT-2024-0031',
      examId: 'EX-2024-0031',
      patientId: 'PAT-2024-0011',
      status: ReportStatus.approved,
      approvedBy: 'د. خالد العتيبي',
      approvedAt: '2024-11-11 10:30:00',
      createdAt: '2024-11-11 09:45:00',
      diagnosis: 'تغير بؤري في إشارة الفص الصدغي الأيمن — يُرجح أن يكون من أصل دبقي أو نزع الميالين. يُوصى بالربط السريري.',
      clinicalNotes: 'يُعاني المريض من صداع متفاقم منذ 3 أسابيع. لا توجد عجز عصبي بؤري عند الفحص. يُظهر الرنين المغناطيسي منطقة بؤرية ذات فرط إشارة T2 في الفص الصدغي الأيمن دون تأثير كتلي أو وذمة محيطة.',
      aiReviewSummary: 'كشف تحليل الذكاء الاصطناعي منطقة الفص الصدغي الأيمن ذات الأهمية بثقة 92٪. اعتبر الطبيب المعالج النتائج معلومات داعمة ذات صلة سريرية.',
      treatmentPlan: TreatmentPlan(
        summary: 'إدارة محافظة مع مراقبة عن كثب. إحالة إلى طب الأعصاب لمزيد من التقييم.',
        medications: const [
          Medication(
            name: 'أسيتامينوفين 500 ملغ',
            dosage: 'قرص واحد كل 8 ساعات عند الحاجة للصداع',
            duration: '7 أيام',
          ),
          Medication(
            name: 'فيتامين د3 2000 وحدة دولية',
            dosage: 'كبسولة واحدة يومياً مع الوجبة',
            duration: '30 يوماً',
          ),
        ],
        followUp: 'إعادة رنين الدماغ بعد 3 أشهر. حجز موعد في عيادة الأعصاب خلال أسبوعين.',
        instructions: 'تجنب التعرض المفرط للشاشات. أبلغ عن أي أعراض عصبية جديدة (تغيرات في الرؤية، ضعف، مشاكل في النطق) إلى قسم الطوارئ فوراً.',
      ),
    );

    users.addAll([
      SystemUser(
        id: 'U001',
        name: 'د. محمد الرشيدي',
        role: UserRole.admin,
        status: 'active',
        lastLogin: '2024-11-26 08:00',
      ),
      SystemUser(
        id: 'U002',
        name: 'سارة الفارسي',
        role: UserRole.receptionist,
        status: 'active',
        lastLogin: '2024-11-26 07:45',
      ),
      SystemUser(
        id: 'U003',
        name: 'أحمد الزهراني',
        role: UserRole.radiology,
        status: 'active',
        lastLogin: '2024-11-26 08:30',
      ),
      SystemUser(
        id: 'U004',
        name: 'د. خالد العتيبي',
        role: UserRole.doctor,
        status: 'active',
        lastLogin: '2024-11-26 09:00',
      ),
      SystemUser(
        id: 'U005',
        name: 'نور السيد',
        role: UserRole.patient,
        status: 'active',
        lastLogin: '2024-11-20 15:00',
      ),
      SystemUser(
        id: 'U006',
        name: 'د. ليلى حسن',
        role: UserRole.doctor,
        status: 'inactive',
        lastLogin: '2024-11-01 10:00',
      ),
    ]);

    auditLogs.addAll(const [
      AuditLog(
        id: 'LOG-001',
        user: 'سارة الفارسي',
        action: 'تسجيل مريض',
        target: 'PAT-2024-0015',
        time: '2024-11-26 11:42',
      ),
      AuditLog(
        id: 'LOG-002',
        user: 'أحمد الزهراني',
        action: 'رفع صور الرنين',
        target: 'EX-2024-0032',
        time: '2024-11-26 10:55',
      ),
      AuditLog(
        id: 'LOG-003',
        user: 'د. خالد العتيبي',
        action: 'تم اعتماد التقرير',
        target: 'RPT-2024-0031',
        time: '2024-11-26 09:30',
      ),
      AuditLog(
        id: 'LOG-004',
        user: 'أحمد الزهراني',
        action: 'بدء معالجة الذكاء الاصطناعي',
        target: 'EX-2024-0032',
        time: '2024-11-26 09:00',
      ),
      AuditLog(
        id: 'LOG-005',
        user: 'سارة الفارسي',
        action: 'تم عرض ملف المريض',
        target: 'PAT-2024-0011',
        time: '2024-11-25 14:20',
      ),
      AuditLog(
        id: 'LOG-006',
        user: 'د. محمد الرشيدي',
        action: 'تم تغيير حالة المستخدم',
        target: 'U006',
        time: '2024-11-24 11:00',
      ),
      AuditLog(
        id: 'LOG-007',
        user: 'نور السيد',
        action: 'دخول بوابة المريض',
        target: 'PAT-2024-0011',
        time: '2024-11-20 15:00',
      ),
    ]);
  }
}
