import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/auth_messages.dart';
import 'cloudinary_mri_object_storage.dart';
import 'cloudinary_service.dart';

/// Boundary for MRI binaries. Firestore never stores image or PDF bytes.
///
/// During development/testing the active implementation is
/// [CloudinaryMriObjectStorage], which uploads directly to Cloudinary using an
/// unsigned preset (no API key/secret). This is NOT production-grade medical
/// image storage. Firestore keeps only URLs and metadata in the existing
/// `mri_files` collection.
abstract class MriObjectStorage {
  /// Whether an object storage backend is available.
  bool get isAvailable;

  Future<String> upload({
    required String storageKey,
    required Uint8List bytes,
    required String mimeType,
  });

  Future<String?> signedUrl(String storagePath);
}

/// Safe placeholder: keeps the existing storage contract alive without
/// silently writing medical images into Firestore or weakening bucket rules.
class DisabledMriObjectStorage implements MriObjectStorage {
  const DisabledMriObjectStorage();

  @override
  bool get isAvailable => false;

  @override
  Future<String> upload({
    required String storageKey,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    throw StateError(AuthMessages.storageUnavailable);
  }

  @override
  Future<String?> signedUrl(String storagePath) async => null;
}

/// Testing phase: direct unsigned image uploads go to Cloudinary.
///
/// Replace this provider with a signed, access-controlled uploader before any
/// production/medical use.
final mriObjectStorageProvider = Provider<MriObjectStorage>(
  (ref) => CloudinaryMriObjectStorage(ref.watch(cloudinaryServiceProvider)),
);

/// Kept for safe fallbacks and tests that need the previous disabled behaviour.
final disabledMriObjectStorageProvider = Provider<MriObjectStorage>(
  (_) => const DisabledMriObjectStorage(),
);
