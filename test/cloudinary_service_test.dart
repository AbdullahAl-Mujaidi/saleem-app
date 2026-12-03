import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:saleem_app/core/config/cloudinary_config.dart';
import 'package:saleem_app/core/errors/failures.dart';
import 'package:saleem_app/core/errors/result.dart';
import 'package:saleem_app/core/storage/cloudinary_service.dart';
import 'package:saleem_app/features/examinations/domain/entities/examination.dart';

void main() {
  const service = CloudinaryService();

  group('CloudinaryService.validate', () {
    test('accepts a supported image within the size limit', () {
      final bytes = Uint8List.fromList(List<int>.filled(1024, 1));
      expect(service.validate(bytes: bytes, fileName: 'sample.jpg'), isNull);
      expect(service.validate(bytes: bytes, fileName: 'scan.PNG'), isNull);
    });

    test('rejects empty files', () {
      final failure = service.validate(
        bytes: Uint8List(0),
        fileName: 'sample.png',
      );
      expect(failure, isA<UploadFailure>());
    });

    test('rejects unsupported formats (including DICOM)', () {
      final failure = service.validate(
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        fileName: 'brain.dcm',
      );
      expect(failure, isA<UploadFailure>());
      expect(failure!.message, contains('غير مدعومة'));
    });

    test('rejects images larger than 50 MB', () {
      // Avoid allocating 50 MB: test the boundary via the constant instead.
      expect(CloudinaryService.maxUploadBytes, 50 * 1024 * 1024);
      final bytes = Uint8List(CloudinaryService.maxUploadBytes + 1);
      final failure = service.validate(bytes: bytes, fileName: 'large.png');
      expect(failure, isA<UploadFailure>());
      expect(failure!.message, contains('50'));
    });
  });

  group('CloudinaryConfig', () {
    test('uses the unsigned preset without any secret', () {
      expect(CloudinaryConfig.cloudName, 'fk7eig9w');
      expect(CloudinaryConfig.uploadPreset, 'saleem_upload');
      expect(CloudinaryConfig.resourceType, 'image');
      expect(
        CloudinaryConfig.uploadUri().toString(),
        'https://api.cloudinary.com/v1_1/fk7eig9w/image/upload',
      );
    });
  });

  test('Result type stays compatible with repository usage', () {
    const result = Success<int>(1);
    expect(result, isA<Success<int>>());
  });

  test('unsigned preset whitelist error is actionable and credential-free', () {
    final failure = CloudinaryService.mapServerFailure(
      'Upload preset must be whitelisted for unsigned uploads',
    );
    expect(failure, isA<UploadFailure>());
    expect(failure.message, contains('saleem_upload'));
    expect(failure.message, contains('Unsigned'));
    expect(failure.message, contains('fk7eig9w'));
    expect(failure.message.toLowerCase(), isNot(contains('secret')));
    expect(failure.message.toLowerCase(), isNot(contains('api_key')));
  });

  test('missing preset and generic errors are mapped safely', () {
    final missing = CloudinaryService.mapServerFailure(
      'Upload preset not found',
    );
    expect(missing.message, contains('غير موجود'));
    final generic = CloudinaryService.mapServerFailure('Something odd happened');
    expect(generic.message, contains('حاول مرة أخرى'));
  });

  test('MriFileInfo carries Cloudinary metadata without breaking old data', () {
    const legacy = MriFileInfo(
      name: 'old.png',
      sizeLabel: '1 كيلوبايت',
      typeLabel: 'PNG',
    );
    expect(legacy.imageUrl, isNull);
    expect(legacy.publicId, isNull);

    const uploaded = MriFileInfo(
      name: 'new.png',
      sizeLabel: '1 كيلوبايت',
      typeLabel: 'PNG',
      imageUrl: 'https://res.cloudinary.com/fk7eig9w/image/upload/sample.png',
      publicId: 'saleem/123',
    );
    expect(uploaded.imageUrl, contains('res.cloudinary.com/fk7eig9w'));
    expect(uploaded.publicId, 'saleem/123');
  });
}
