import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saleem_app/core/utils/email_launcher.dart';
import 'package:saleem_app/core/widgets/app_dialogs.dart';
import 'package:saleem_app/features/authentication/presentation/pages/login_page.dart';
import 'package:saleem_app/features/medical_reports/domain/entities/medical_report.dart';

void main() {
  group('Email helpers', () {
    test('isValidEmail validates common email formats', () {
      expect(isValidEmail('doctor@saleem.demo'), isTrue);
      expect(isValidEmail('  user.name+1@hospital.org  '), isTrue);
      expect(isValidEmail(''), isFalse);
      expect(isValidEmail('admin'), isFalse);
      expect(isValidEmail('user@'), isFalse);
      expect(isValidEmail('user@domain'), isFalse);
      expect(isValidEmail('user domain@example.com'), isFalse);
    });

    test('buildMailtoUri uses percent-encoding without literal plus signs', () {
      final uri = buildMailtoUri(
        to: 'patient@saleem.demo',
        subject: 'بيانات حسابك في سليم',
        body: 'مرحباً بك\nالبريد: patient@saleem.demo',
      );

      expect(uri.scheme, 'mailto');
      expect(uri.path, 'patient@saleem.demo');
      expect(uri.query, isNot(contains('+')));
      expect(
        Uri.decodeComponent(uri.toString()),
        contains('بيانات حسابك في سليم'),
      );
    });

    test('buildAccountCredentialsEmail includes email, password, and role', () {
      final msg = buildAccountCredentialsEmail(
        recipientName: 'د. خالد',
        email: 'doctor@saleem.demo',
        password: 'MyPassword123',
        roleLabel: 'الطبيب المعالج',
      );

      expect(msg.subject, contains('سليم'));
      expect(msg.body, contains('د. خالد'));
      expect(msg.body, contains('الطبيب المعالج'));
      expect(msg.body, contains('doctor@saleem.demo'));
      expect(msg.body, contains('MyPassword123'));
    });

    test('buildMedicalReportEmail formats diagnosis and treatment plan', () {
      final report = MedicalReport(
        id: 'rep-1',
        reportNumber: 'RP-2026-000010',
        patientId: 'pat-1',
        examId: 'exam-1',
        status: ReportStatus.approved,
        createdAt: '2026-12-01',
        diagnosis: 'سليم ولا توجد علامات غير طبيعية',
        clinicalNotes: 'حالة مستقرة',
        treatmentPlan: TreatmentPlan(
          summary: 'متابعة دورية كل 6 أشهر',
          medications: const [
            Medication(
              name: 'فيتامين د',
              dosage: 'حبة يومياً',
              duration: '30 يوماً',
            ),
          ],
          followUp: 'زيارة بعد 6 أشهر',
          instructions: 'شرب الماء بانتظام',
        ),
        aiReviewSummary: '',
      );

      final msg = buildMedicalReportEmail(
        report: report,
        patientName: 'نور السيد',
        examType: 'رنين الدماغ',
      );

      expect(msg.subject, contains('RP-2026-000010'));
      expect(msg.body, contains('نور السيد'));
      expect(msg.body, contains('رنين الدماغ'));
      expect(msg.body, contains('سليم ولا توجد علامات غير طبيعية'));
      expect(msg.body, contains('متابعة دورية كل 6 أشهر'));
      expect(msg.body, contains('فيتامين د'));
      expect(msg.body, contains('زيارة بعد 6 أشهر'));
      expect(msg.body, contains('شرب الماء بانتظام'));
    });
  });

  group('LoginPage email field and live validation', () {
    Widget buildLoginApp() {
      return const ProviderScope(
        child: MaterialApp(
          locale: Locale('ar'),
          supportedLocales: [Locale('ar'), Locale('en')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: LoginPage(),
        ),
      );
    }

    testWidgets('shows email label and validates email live while typing',
        (tester) async {
      await tester.pumpWidget(buildLoginApp());
      await tester.pumpAndSettle();

      expect(find.text('البريد الإلكتروني'), findsOneWidget);
      expect(find.text('اسم المستخدم'), findsNothing);

      final emailField = find.byType(TextField).first;
      await tester.enterText(emailField, 'invalid-email');
      await tester.pump();
      expect(find.text('يرجى إدخال بريد إلكتروني صحيح.'), findsOneWidget);

      await tester.enterText(emailField, 'doctor@saleem.demo');
      await tester.pump();
      expect(find.text('يرجى إدخال بريد إلكتروني صحيح.'), findsNothing);
    });

    testWidgets('showNotifyUserEmailDialog renders email, password and button',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showNotifyUserEmailDialog(
                  context,
                  title: 'تم إنشاء حساب المستخدم',
                  recipientName: 'أحمد',
                  email: 'ahmed@saleem.demo',
                  password: 'Pass1234',
                  roleLabel: 'الاستقبال',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('تم إنشاء حساب المستخدم'), findsOneWidget);
      expect(find.text('البريد الإلكتروني: ahmed@saleem.demo'), findsOneWidget);
      expect(find.text('كلمة المرور: Pass1234'), findsOneWidget);
      expect(find.text('إخبار المستخدم'), findsOneWidget);
    });
  });
}
