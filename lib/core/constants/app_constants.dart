abstract final class AppConstants {
  static const demoAiDisclaimerAr =
      'نتائج الذكاء الاصطناعي للعرض التوضيحي فقط، ويجب ألا تُستخدم للتشخيص أو العلاج الطبي.';
  static const demoAiDisclaimerEn =
      'AI results are for demonstration purposes only and must not be used for medical diagnosis or treatment.';

  /// Required disclaimer for the live research API. The model has three glioma
  /// grade classes and no healthy class, so its output is not a diagnosis.
  static const researchAiDisclaimerAr =
      'هذه النتائج تجريبية لنظام بحثي غير معتمد سريريًا. النموذج يصنف ثلاث درجات '
      'من الورم الدبقي (Glioma) ولا يتضمن فئة «سليم». لا تُستخدم النتائج لاتخاذ '
      'أي قرار طبي أو لتوجيه العلاج، ويجب مراجعتها من طبيب مختص.';

  static const demoEnvironmentNoteAr =
      'البيانات المُحمّلة للعرض مُميّزة بوضوح. المصادقة الحقيقية عبر Firebase Auth.';
  static const lowConfidenceThreshold = 70;
  static const maxUploadMb = 50;
  static const patientInstructionsPrefix = 'تعليمات المريض: ';
}
