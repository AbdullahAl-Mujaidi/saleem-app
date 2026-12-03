/// Cloudinary settings for the SALEEM development/testing phase only.
///
/// The upload is UNSIGNED: no API key and no API secret are ever used or
/// stored in this app. Unsigned presets are public by design, so this must
/// never be treated as production-grade storage for medical images.
abstract final class CloudinaryConfig {
  static const String cloudName = 'fk7eig9w';
  static const String uploadPreset = 'saleem_upload';
  static const String resourceType = 'image';
  static const String folder = 'saleem/examinations';

  /// Development/testing warning shown in the upload screen.
  static const String testingNoteAr =
      'وضع الاختبار فقط: تُرفع صور عادية غير حساسة إلى Cloudinary عبر رفع غير موقّع. هذه ليست مخزناً طبياً آمناً للإنتاج.';

  static Uri uploadUri() => Uri.https(
        'api.cloudinary.com',
        '/v1_1/$cloudName/$resourceType/upload',
      );
}
