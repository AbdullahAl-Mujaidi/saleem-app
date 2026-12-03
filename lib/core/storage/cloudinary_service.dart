import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/cloudinary_config.dart';
import '../errors/auth_messages.dart';
import '../errors/failures.dart';
import '../errors/result.dart';
import '../firebase/firestore_backend.dart';

/// Result of a successful Cloudinary unsigned image upload.
class CloudinaryUploadResult {
  const CloudinaryUploadResult({
    required this.secureUrl,
    required this.publicId,
    required this.assetFolder,
    required this.bytes,
    required this.format,
    required this.mimeType,
  });

  final String secureUrl;
  final String publicId;
  final String assetFolder;
  final int bytes;
  final String format;
  final String mimeType;
}

/// Reusable Cloudinary Image Upload API client for the testing phase.
///
/// Uses an UNSIGNED upload preset. No API key or API secret is used. The image
/// bytes are sent as multipart form data directly from Flutter.
class CloudinaryService {
  const CloudinaryService({this.timeout = const Duration(seconds: 60)});

  final Duration timeout;

  /// Formats accepted by the existing image picker flow.
  static const Set<String> allowedExtensions = <String>{
    'png',
    'jpg',
    'jpeg',
    'webp',
    'bmp',
  };

  static const int maxUploadBytes = 50 * 1024 * 1024;

  /// Uploads one image and returns typed app failures instead of throwing.
  Future<Result<CloudinaryUploadResult>> uploadImage({
    required Uint8List bytes,
    required String fileName,
    String? mimeType,
  }) async {
    final validation = validate(bytes: bytes, fileName: fileName);
    if (validation != null) return Err(validation);

    if (kIsWeb) {
      return const Err(
        UploadFailure('الرفع إلى Cloudinary غير مدعوم على الويب في هذه النسخة.'),
      );
    }

    try {
      final client = HttpClient();
      client.connectionTimeout = timeout;
      final request = await client.postUrl(CloudinaryConfig.uploadUri());
      request.headers.set('Accept', 'application/json');

      final extension = _extension(fileName);
      final detectedMime = _mimeType(extension, mimeType);
      final publicId = 'saleem_${DateTime.now().microsecondsSinceEpoch}';
      const boundary = 'SALEEM_BOUNDARY';

      final body = <int>[
        ..._field(boundary, 'upload_preset', CloudinaryConfig.uploadPreset),
        ..._field(boundary, 'folder', CloudinaryConfig.folder),
        ..._field(boundary, 'public_id', publicId),
        // `resource_type` is already part of the endpoint URL (/image/upload)
        // and is NOT an allowed unsigned form field. Do not send it here.
        ...utf8.encode(
          '--$boundary\r\n'
          'Content-Disposition: form-data; name="file"; filename="$fileName"\r\n'
          'Content-Type: $detectedMime\r\n\r\n',
        ),
        ...bytes,
        ...utf8.encode('\r\n--$boundary--\r\n'),
      ];
      request.headers.set(
        'Content-Type',
        'multipart/form-data; boundary=$boundary',
      );
      request.contentLength = body.length;
      request.add(body);

      final response = await request.close().timeout(timeout);
      final raw = await utf8.decoder.bind(response).join();
      final cldError = response.headers.value('x-cld-error');
      client.close();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = _serverMessage(raw, cldError);
        debugBackend(
          'cloudinary_upload_status',
          StateError('HTTP ${response.statusCode}'),
          context: _safeError(message),
        );
        return Err(mapServerFailure(message));
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const Err(
          UploadFailure('استجابة غير متوقعة من Cloudinary.'),
        );
      }
      if (decoded['error'] != null) {
        final message = _serverMessage(raw, cldError);
        debugBackend('cloudinary_upload_error', StateError(message));
        return Err(mapServerFailure(message));
      }
      final secureUrl = decoded['secure_url'] as String?;
      final returnedPublicId = decoded['public_id'] as String?;
      if (secureUrl == null ||
          secureUrl.isEmpty ||
          !secureUrl.startsWith('https://') ||
          returnedPublicId == null ||
          returnedPublicId.isEmpty) {
        debugBackend(
          'cloudinary_upload_response',
          StateError('missing secure_url or public_id'),
        );
        return const Err(
          UploadFailure('لم يتم استلام رابط الصورة من Cloudinary.'),
        );
      }

      return Success(
        CloudinaryUploadResult(
          secureUrl: secureUrl,
          publicId: returnedPublicId,
          assetFolder: decoded['folder'] as String? ?? CloudinaryConfig.folder,
          bytes: (decoded['bytes'] as num?)?.toInt() ?? bytes.lengthInBytes,
          format: (decoded['format'] as String? ?? extension).toLowerCase(),
          mimeType: detectedMime,
        ),
      );
    } on Object catch (e) {
      debugBackend('cloudinary_upload', e);
      if (_isNetworkError(e)) {
        return Err(AuthFailure(AuthMessages.noInternet));
      }
      return const Err(
        UploadFailure('تعذر رفع الصورة إلى Cloudinary. حاول مرة أخرى.'),
      );
    }
  }

  /// Shared validation used before the picker delegates to this service.
  UploadFailure? validate({
    required Uint8List bytes,
    required String fileName,
  }) {
    if (bytes.isEmpty) {
      return const UploadFailure('لم يتم اختيار صورة صالحة للرفع.');
    }
    final extension = _extension(fileName);
    if (!allowedExtensions.contains(extension)) {
      return const UploadFailure(
        'صيغة الملف غير مدعومة. استخدم PNG أو JPG أو WEBP.',
      );
    }
    if (bytes.lengthInBytes > maxUploadBytes) {
      return const UploadFailure('حجم الصورة يتجاوز 50 ميجابايت.');
    }
    return null;
  }

  List<int> _field(String boundary, String name, String value) => utf8.encode(
        '--$boundary\r\n'
        'Content-Disposition: form-data; name="$name"\r\n\r\n'
        '$value\r\n',
      );

  String _extension(String name) {
    final dot = name.lastIndexOf('.');
    return dot >= 0 ? name.substring(dot + 1).toLowerCase() : '';
  }

  String _mimeType(String extension, String? picked) {
    if (picked != null && picked.startsWith('image/')) return picked;
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'bmp':
        return 'image/bmp';
      default:
        return 'image/png';
    }
  }

  bool _isNetworkError(Object error) {
    final text = error.toString().toLowerCase();
    return error is SocketException ||
        text.contains('socket') ||
        text.contains('host') ||
        text.contains('connection') ||
        text.contains('timed out') ||
        text.contains('network');
  }

  /// Extracts Cloudinary's own error text from the `X-Cld-Error` header or the
  /// JSON `error.message` field. Technical details stay in debug logs only.
  static String _serverMessage(String body, String? header) {
    final fromHeader = header?.trim();
    if (fromHeader != null && fromHeader.isNotEmpty) return fromHeader;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map) {
          final message = error['message'];
          if (message is String && message.trim().isNotEmpty) {
            return message.trim();
          }
        }
        final message = decoded['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } on Object {
      // Fall through to the raw body.
    }
    return body.trim();
  }

  /// Converts a known Cloudinary configuration error into an actionable,
  /// user-facing Arabic message. No credentials are ever shown.
  static UploadFailure mapServerFailure(String message) {
    final text = message.toLowerCase();
    if (text.contains('preset must be whitelisted') ||
        text.contains('not in whitelist') ||
        (text.contains('preset') && text.contains('unsigned'))) {
      return UploadFailure(
        'إعداد Cloudinary غير مكتمل: الإعداد "${CloudinaryConfig.uploadPreset}" '
        'ما زال على وضع Signed. غيّره إلى Unsigned من '
        'Cloudinary Console ← Settings ← Upload ← Upload presets '
        'لحساب ${CloudinaryConfig.cloudName}، ثم أعد المحاولة.',
      );
    }
    if (text.contains('preset not found') ||
        text.contains('invalid upload preset')) {
      return UploadFailure(
        'إعداد Cloudinary غير مكتمل: الإعداد "${CloudinaryConfig.uploadPreset}" '
        'غير موجود في حساب ${CloudinaryConfig.cloudName}.',
      );
    }
    if (text.contains('cloud name') || text.contains('unknown cloud')) {
      return const UploadFailure(
        'تعذر الاتصال بحساب Cloudinary. راجع إعداد Cloud Name.',
      );
    }
    if (text.contains('unsupported') && text.contains('parameter')) {
      return UploadFailure(
        'إعداد Cloudinary يرفض أحد المعاملات. راجع إعدادات الإعداد '
        '"${CloudinaryConfig.uploadPreset}".',
      );
    }
    return const UploadFailure(
      'تعذر رفع الصورة إلى Cloudinary. حاول مرة أخرى.',
    );
  }

  /// Cloudinary error text can contain technical details; keep only a short,
  /// sanitized excerpt for the debug console.
  String _safeError(String message) {
    final text = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text.length > 200 ? text.substring(0, 200) : text;
  }
}

/// Riverpod provider so repositories and UI share the same service instance.
final cloudinaryServiceProvider = Provider<CloudinaryService>(
  (_) => const CloudinaryService(),
);
