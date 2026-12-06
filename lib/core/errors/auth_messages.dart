/// User-facing login messages.
///
/// These strings are safe to display: they never reveal whether an account
/// exists, and they never contain technical details, endpoints or secrets.
/// Technical causes are logged separately in debug builds only.
abstract final class AuthMessages {
  static const String wrongPassword = 'كلمة المرور غير صحيحة، يرجى المحاولة مجددًا.';
  static const String invalidCredentials =
      'لم نتمكن من تسجيل الدخول، تحقق من بياناتك.';
  static const String noInternet =
      'لا يوجد اتصال بالإنترنت، تحقق من الشبكة وحاول مجددًا.';
  static const String authNetworkFailed =
      'تعذر الاتصال بخدمة الحسابات أثناء إنشاء الحساب. '
      'تحقق من الإنترنت ومن خدمات Google Play على الجهاز، ثم أعد المحاولة.';
  static const String serverUnavailable =
      'تعذر الاتصال بالخادم حاليًا، حاول لاحقًا.';
  static const String notConfigured = 'إعدادات الاتصال بالخادم غير مكتملة.';
  static const String notActivated =
      'حسابك غير مفعل، يرجى التواصل مع الإدارة.';
  static const String disabled =
      'لا يمكنك تسجيل الدخول بهذا الحساب، يرجى مراجعة الإدارة.';
  static const String unexpected =
      'حدث خطأ غير متوقع، يرجى المحاولة مجددًا.';
  static const String permissionDenied = 'لا تملك صلاحية لهذه العملية.';
  static const String storageUnavailable =
      'خدمة تخزين صور الرنين غير متاحة حاليًا.';
  static const String success = 'تم تسجيل الدخول بنجاح.';

  // Email verification
  static const String emailVerificationRequired =
      'يرجى تأكيد بريدك الإلكتروني قبل تسجيل الدخول.';
  static const String verificationTitle = 'تحقق من بريدك الإلكتروني';
  static const String verificationBody =
      'تم إرسال رسالة التحقق إلى بريدك الإلكتروني. يرجى فتح بريدك والضغط على رابط التفعيل حتى تتمكن من استخدام حسابك في سليم.';
  static const String verificationHint =
      'بعد فتح الرابط اضغط «التحقق من حالة البريد»، أو عد إلى التطبيق وسيتم الفحص تلقائيًا.';
  static const String verificationSent =
      'تم إعادة إرسال رسالة التحقق إلى بريدك الإلكتروني.';
  static const String verificationSuccess =
      'تم توثيق بريدك الإلكتروني بنجاح.';
  static const String verificationStillPending =
      'لم يتم تأكيد بريدك الإلكتروني بعد. افتح الرابط المرسل إلى بريدك ثم '
      'اضغط «التحقق من حالة البريد».';
  static const String verificationSessionExpired =
      'انتهت جلسة التحقق. يُرجى تسجيل الدخول بالبريد نفسه ثم إعادة المحاولة.';
  static const String verificationWrongAccount =
      'يرجى تسجيل الدخول بالبريد نفسه ثم إعادة إرسال رسالة التحقق.';
  static const String verificationResendLimit =
      'تم إرسال عدة رسائل مؤخرًا. يُرجى الانتظار قليلًا قبل المحاولة مجددًا.';

  /// Cooldown message shown while the resend button is temporarily disabled.
  static String verificationResendWait(int seconds) =>
      'يُرجى الانتظار $seconds ثانية قبل إعادة إرسال رسالة تحقق جديدة.';
  static const String emailQuotaExceeded =
      'تم استنفاد حصة إرسال رسائل Firebase Auth. انتظر تجدد الحصة أو راجع إعدادات Authentication في Firebase Console.';
  static const String verificationExpired =
      'انتهت صلاحية رابط التحقق. يُرجى إعادة إرسال رسالة التحقق.';
  static const String emailInvalid = 'يرجى إدخال بريد إلكتروني صالح.';
  static const String emailAlreadyRegistered = 'هذا البريد الإلكتروني مسجل بالفعل.';

  // Password recovery
  static const String resetEmailSent =
      'إذا كان البريد الإلكتروني مرتبطًا بحساب، فستصلك رسالة تحتوي على رابط إعادة تعيين كلمة المرور.';
  static const String recoveryExpired =
      'انتهت صلاحية رابط الاستعادة. يُرجى طلب رابط جديد.';
  static const String recoveryInvalid =
      'جلسة استعادة كلمة المرور غير صالحة أو منتهية.';
  static const String passwordChanged = 'تم تغيير كلمة المرور بنجاح.';
  static const String passwordsMismatch = 'كلمة المرور وتأكيدها غير متطابقين.';
  static const String passwordTooShort =
      'يجب أن تتكون كلمة المرور من 8 أحرف على الأقل.';
  static const String weakPassword =
      'كلمة المرور ضعيفة. اختر كلمة مرور أطول تحتوي على أحرف وأرقام.';
}

/// An error with an already-sanitized message for the current user.
///
/// Used by the repository when the failure happens after Firebase Auth has
/// accepted the password (profile load, account status, role loading).
class UserFacingAuthException implements Exception {
  const UserFacingAuthException(this.userMessage, {this.cause});

  final String userMessage;
  final Object? cause;

  @override
  String toString() => 'UserFacingAuthException: $userMessage';
}
