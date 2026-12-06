import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/api_config.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/firebase/firestore_backend.dart';

enum MriPredictionFailureKind {
  noInternet,
  backendUnavailable,
  localTunnelVerification,
  timeout,
  invalidImage,
  imageDownload,
  invalidResponse,
  validation,
  serverError,
  unauthorized,
  configuredInsecure,
  webRequestBlocked,
}

/// A safe, user-facing failure from the live Brain MRI service.
///
/// Technical details (status codes, response bodies, paths) are deliberately
/// kept out of [message] so they are never displayed in the UI.
class MriPredictionException implements Exception {
  MriPredictionException(this.kind, {this.statusCode});

  final MriPredictionFailureKind kind;
  final int? statusCode;

  String get message {
    switch (kind) {
      case MriPredictionFailureKind.noInternet:
        return AuthMessages.noInternet;
      case MriPredictionFailureKind.backendUnavailable:
        return 'تعذر الاتصال بخدمة التحليل. قد يكون رابط الخادم المؤقت غير متاح حاليًا.';
      case MriPredictionFailureKind.localTunnelVerification:
        return 'خدمة التحليل محمية حاليًا بصفحة تحقق من LocalTunnel. لا يمكن '
            'للتطبيق تجاوز هذه الصفحة تلقائيًا. افتح رابط الخدمة في المتصفح، '
            'أكمل التحقق، ثم أعد المحاولة.';
      case MriPredictionFailureKind.timeout:
        return 'انتهت مهلة الاتصال بخدمة التحليل. قد يكون النموذج مشغولًا؛ '
            'حاول مرة أخرى بعد قليل.';
      case MriPredictionFailureKind.invalidImage:
        return 'تعذر قراءة صورة الرنين المختارة. اختر صورة PNG أو JPG صالحة.';
      case MriPredictionFailureKind.imageDownload:
        return 'تعذر تنزيل صورة الرنين المحفوظة من التخزين. تحقق من رابط الصورة '
            'ثم حاول مرة أخرى.';
      case MriPredictionFailureKind.invalidResponse:
        return 'أرجعت خدمة التحليل استجابة غير صالحة. لم يتم عرض أي نتيجة.';
      case MriPredictionFailureKind.validation:
        return 'بيانات طلب التحليل غير صالحة. تحقق من العمر والجنس والصورة.';
      case MriPredictionFailureKind.serverError:
        return 'حدث خطأ داخلي في خدمة التحليل، ولم يتم إنشاء نتيجة. حاول لاحقًا.';
      case MriPredictionFailureKind.unauthorized:
        return 'رفض الخادم طلب التحليل. تحقق من إعدادات الوصول ثم حاول مرة أخرى.';
      case MriPredictionFailureKind.configuredInsecure:
        return 'إعداد رابط خدمة التحليل غير آمن. يجب استخدام رابط HTTPS.';
      case MriPredictionFailureKind.webRequestBlocked:
        return 'تعذر الاتصال بخدمة التحليل من المتصفح. قد يكون الخادم لا يسمح '
            'بطلبات المتصفح (CORS) أو لا يوجد اتصال بالإنترنت. شغّل التطبيق على '
            'Android، أو اطلب من مزوّد الخدمة تفعيل CORS.';
    }
  }

  @override
  String toString() =>
      'MriPredictionException(${kind.name}, status: $statusCode)';
}

/// HTTP client for the temporary Colab/FastAPI Brain MRI endpoint.
///
/// The caller receives the decoded JSON map. No placeholder prediction is ever
/// produced: a failed request always throws [MriPredictionException].
///
/// The client works with in-memory bytes instead of `dart:io` files so the same
/// code can run on Android and Flutter web.
class MriPredictionService {
  const MriPredictionService();

  static const int _maxAttempts = 2;
  static const Duration _retryDelay = Duration(seconds: 3);

  /// Sends a multipart/form-data prediction request to `POST /predict`.
  ///
  /// FastAPI field names are exactly: `image`, `age`, `sex`.
  Future<Map<String, dynamic>> predictMri({
    required Uint8List imageBytes,
    required String fileName,
    required int age,
    required String sex,
  }) async {
    _validateInputs(age: age, sex: sex);
    if (!ApiConfig.isHttps) {
      throw MriPredictionException(MriPredictionFailureKind.configuredInsecure);
    }
    if (imageBytes.isEmpty || imageBytes.length > ApiConfig.maxImageBytes) {
      throw MriPredictionException(MriPredictionFailureKind.invalidImage);
    }

    // The free tunnel intermittently drops connections. A prediction request
    // has no side effects, so a single immediate retry is safe and avoids
    // showing an error for a request that the backend never received.
    MriPredictionException? lastFailure;
    for (var attempt = 1; attempt <= _maxAttempts; attempt++) {
      final client = http.Client();
      try {
        final request = http.MultipartRequest('POST', ApiConfig.predictUri)
          ..headers['Accept'] = 'application/json'
          ..fields['age'] = age.toString()
          ..fields['sex'] = sex.trim().toUpperCase()
          ..files.add(
            http.MultipartFile.fromBytes(
              'image',
              imageBytes,
              filename: fileName,
            ),
          );

        final streamed = await client
            .send(request)
            .timeout(ApiConfig.connectionTimeout);
        final response = await http.Response.fromStream(streamed)
            .timeout(ApiConfig.responseTimeout);

        return _decodeResponse(response);
      } on TimeoutException {
        // Do not retry inference timeouts: the server may still be processing
        // the first request and a second one would only add more load.
        throw MriPredictionException(MriPredictionFailureKind.timeout);
      } on http.ClientException catch (e) {
        lastFailure = _clientFailure(e);
        if (attempt < _maxAttempts) {
          await Future<void>.delayed(_retryDelay);
          continue;
        }
        throw lastFailure;
      } finally {
        client.close();
      }
    }
    throw lastFailure ??
        MriPredictionException(MriPredictionFailureKind.backendUnavailable);
  }

  /// Downloads an already-stored MRI image and forwards it to [predictMri].
  ///
  /// Used when the user starts a prediction from the AI jobs or MRI viewer
  /// screen, where only the persisted Cloudinary URL is available.
  Future<Map<String, dynamic>> predictMriFromUrl({
    required String imageUrl,
    required int age,
    required String sex,
  }) async {
    final uri = Uri.tryParse(imageUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw MriPredictionException(MriPredictionFailureKind.invalidImage);
    }

    final client = http.Client();
    try {
      final response = await client.get(uri).timeout(ApiConfig.responseTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw MriPredictionException(
          MriPredictionFailureKind.invalidImage,
          statusCode: response.statusCode,
        );
      }
      if (response.bodyBytes.isEmpty ||
          response.bodyBytes.length > ApiConfig.maxImageBytes) {
        throw MriPredictionException(MriPredictionFailureKind.invalidImage);
      }

      return await predictMri(
        imageBytes: response.bodyBytes,
        fileName: _imageFileName(uri, response.headers['content-type']),
        age: age,
        sex: sex,
      );
    } on TimeoutException {
      throw MriPredictionException(MriPredictionFailureKind.timeout);
    } on http.ClientException catch (e) {
      debugBackend('mri_image_download', e);
      throw MriPredictionException(MriPredictionFailureKind.imageDownload);
    } finally {
      client.close();
    }
  }

  void _validateInputs({required int age, required String sex}) {
    if (age < 0 || age > 130) {
      throw MriPredictionException(MriPredictionFailureKind.validation);
    }
    final normalized = sex.trim().toUpperCase();
    if (!const <String>{'M', 'F', 'UNKNOWN'}.contains(normalized)) {
      throw MriPredictionException(MriPredictionFailureKind.validation);
    }
  }

  MriPredictionException _clientFailure(http.ClientException error) {
    // The low-level message never reaches the UI; it is only a diagnostic for
    // tunnel/network problems (no image bytes or patient data are logged).
    debugBackend('mri_predict_client', error);
    final text = '${error.message} ${error.uri ?? ''}'.toLowerCase();
    final offline =
        text.contains('failed host lookup') ||
        text.contains('network is unreachable') ||
        text.contains('name or service not known') ||
        text.contains('no address associated');
    if (kIsWeb && !offline) {
      return MriPredictionException(MriPredictionFailureKind.webRequestBlocked);
    }
    return MriPredictionException(
      offline
          ? MriPredictionFailureKind.noInternet
          : MriPredictionFailureKind.backendUnavailable,
    );
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    final contentType = response.headers['content-type']?.toLowerCase() ?? '';
    final body = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
    final lowerBody = body.toLowerCase();

    final looksLikeHtml =
        contentType.contains('text/html') ||
        lowerBody.startsWith('<!doctype html') ||
        lowerBody.startsWith('<html') ||
        lowerBody.contains('<html');
    final looksLikeTunnelPage =
        lowerBody.contains('localtunnel') ||
        (lowerBody.contains('tunnel') &&
            (lowerBody.contains('verify') ||
                lowerBody.contains('reminder') ||
                lowerBody.contains('password') ||
                lowerBody.contains('security')));
    if (looksLikeHtml || looksLikeTunnelPage) {
      debugBackend(
        'mri_predict_verification',
        StateError('LocalTunnel verification page'),
      );
      throw MriPredictionException(
        MriPredictionFailureKind.localTunnelVerification,
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      debugBackend(
        'mri_predict_status',
        StateError('HTTP ${response.statusCode}'),
      );
      throw MriPredictionException(
        _failureForStatus(response.statusCode),
        statusCode: response.statusCode,
      );
    }

    if (body.isEmpty) {
      debugBackend('mri_predict_response', StateError('Empty response body'));
      throw MriPredictionException(MriPredictionFailureKind.invalidResponse);
    }

    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      debugBackend(
        'mri_predict_response',
        StateError('JSON root is ${decoded.runtimeType}'),
      );
      throw MriPredictionException(MriPredictionFailureKind.invalidResponse);
    } on MriPredictionException {
      rethrow;
    } on FormatException {
      debugBackend('mri_predict_response', StateError('Invalid JSON'));
      throw MriPredictionException(MriPredictionFailureKind.invalidResponse);
    }
  }

  MriPredictionFailureKind _failureForStatus(int status) {
    if (status == 401 || status == 403) {
      return MriPredictionFailureKind.unauthorized;
    }
    if (status == 404) {
      return MriPredictionFailureKind.backendUnavailable;
    }
    if (status == 408 || status == 504) {
      return MriPredictionFailureKind.timeout;
    }
    // LocalTunnel returns 502/503 when the tunnel itself is offline, before a
    // request can reach FastAPI. This is not a model/server error.
    if (status == 502 || status == 503) {
      return MriPredictionFailureKind.backendUnavailable;
    }
    if (status == 422 || status == 400) {
      return MriPredictionFailureKind.validation;
    }
    if (status == 429) {
      return MriPredictionFailureKind.backendUnavailable;
    }
    if (status >= 500) return MriPredictionFailureKind.serverError;
    return MriPredictionFailureKind.invalidResponse;
  }

  String _imageFileName(Uri uri, String? contentType) {
    final last = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
    if (last.contains('.') && last.length <= 120) return last;
    final type = contentType?.toLowerCase() ?? '';
    if (type.contains('png')) return 'mri.png';
    if (type.contains('webp')) return 'mri.webp';
    if (type.contains('bmp')) return 'mri.bmp';
    return 'mri.jpg';
  }
}

/// Riverpod provider so the repository and future screens share one client.
final mriPredictionServiceProvider = Provider<MriPredictionService>(
  (ref) => const MriPredictionService(),
);
