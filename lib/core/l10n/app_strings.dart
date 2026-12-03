import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings(this.locale);
  final Locale locale;

  bool get isAr => locale.languageCode == 'ar';

  static AppStrings of(BuildContext context) {
    return AppStrings(Localizations.localeOf(context));
  }

  String get appName => isAr ? 'سليم' : 'SALEEM';
  String get welcome => isAr ? 'مرحباً بك في سليم' : 'Welcome to SALEEM';
  String get loginTagline => isAr
      ? 'منصة الرعاية الذكية وتحليل صور الرنين المغناطيسي'
      : 'Smart clinical care & MRI intelligence platform';
  String get loginSubtitle =>
      isAr ? 'سجّل دخولك للمتابعة' : 'Sign in to continue';
  String get username => isAr ? 'البريد الإلكتروني' : 'Email';
  String get password => isAr ? 'كلمة المرور' : 'Password';
  String get login => isAr ? 'تسجيل الدخول' : 'Sign in';
  String get forgotPassword => isAr ? 'نسيت كلمة المرور؟' : 'Forgot password?';

  String get usernameRequired =>
      isAr ? 'البريد الإلكتروني مطلوب.' : 'Email is required.';
  String get emailInvalid => isAr
      ? 'يرجى إدخال بريد إلكتروني صحيح.'
      : 'Please enter a valid email address.';
  String get passwordRequired =>
      isAr ? 'كلمة المرور مطلوبة.' : 'Password is required.';
  String get loggingIn => isAr ? 'جارٍ تسجيل الدخول…' : 'Signing in…';
  String get dashboard => isAr ? 'لوحة التحكم' : 'Dashboard';
  String get patients => isAr ? 'المرضى' : 'Patients';
  String get users => isAr ? 'المستخدمون' : 'Users';
  String get audit => isAr ? 'التدقيق' : 'Audit';
  String get settings => isAr ? 'الإعدادات' : 'Settings';
  String get logout => isAr ? 'تسجيل الخروج' : 'Logout';
  String get register => isAr ? 'تسجيل مريض' : 'Register';
  String get upload => isAr ? 'رفع صورة' : 'Upload';
  String get aiJobs => isAr ? 'الذكاء الاصطناعي' : 'AI Jobs';
  String get myPatients => isAr ? 'مرضاي' : 'My patients';
  String get reports => isAr ? 'التقارير' : 'Reports';
  String get myReports => isAr ? 'تقاريري' : 'My reports';
  String get betterHealth =>
      isAr ? 'معاً نحو صحة أفضل' : 'Together toward better health';

  // Common UI strings
  String get retry => isAr ? 'إعادة المحاولة' : 'Retry';
  String get cancel => isAr ? 'إلغاء' : 'Cancel';
  String get confirm => isAr ? 'تأكيد' : 'Confirm';
  String get close => isAr ? 'إغلاق' : 'Close';
  String get notifications => isAr ? 'الإشعارات' : 'Notifications';
  String get noNotifications =>
      isAr ? 'لا توجد إشعارات.' : 'No notifications.';
  String get languageLabel => isAr ? 'العربية' : 'English';
  String get switchLanguage =>
      isAr ? 'تبديل إلى English' : 'Switch to العربية';
  String get patientDetail => isAr ? 'ملف المريض' : 'Patient Record';
  String get registerPatient => isAr ? 'تسجيل مريض' : 'Register Patient';
  String get registerExam => isAr ? 'تسجيل فحص' : 'Register Exam';
  String get mriUpload => isAr ? 'رفع صورة الرنين' : 'MRI Upload';
  String get mriViewer => isAr ? 'عارض الرنين' : 'MRI Viewer';
  String get aiProcessing => isAr ? 'معالجة التحليل' : 'AI Processing';
  String get aiResult => isAr ? 'نتيجة التحليل' : 'AI Result';
  String get aiReview => isAr ? 'مراجعة النتيجة' : 'AI Review';
  String get diagnosis => isAr ? 'التشخيص الطبي' : 'Clinical Diagnosis';
  String get treatmentPlan => isAr ? 'الخطة العلاجية' : 'Treatment Plan';
  String get reportDetail => isAr ? 'التقرير الطبي' : 'Medical Report';
  String get radiologyReport => isAr ? 'تقرير الأشعة' : 'Radiology Report';
  String get unauthorized => isAr ? 'صلاحية غير متاحة' : 'Access Restricted';
}
