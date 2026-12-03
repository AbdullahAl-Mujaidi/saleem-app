import 'dart:typed_data';

import '../errors/failures.dart';
import '../errors/result.dart';
import 'cloudinary_service.dart';
import 'mri_storage.dart';

/// Adapts [CloudinaryService] to the existing storage boundary used by the
/// examination repository. No binary is ever written into Firestore.
class CloudinaryMriObjectStorage implements MriObjectStorage {
  const CloudinaryMriObjectStorage(this._service);

  final CloudinaryService _service;

  @override
  bool get isAvailable => true;

  @override
  Future<String> upload({
    required String storageKey,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final result = await _service.uploadImage(
      bytes: bytes,
      fileName: storageKey,
      mimeType: mimeType,
    );
    return switch (result) {
      Success(:final value) => value.secureUrl,
      Err(:final failure) => throw UploadFailure(failure.message),
    };
  }

  @override
  Future<String?> signedUrl(String storagePath) async => null;
}
