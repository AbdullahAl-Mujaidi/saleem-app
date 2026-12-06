import 'package:flutter_test/flutter_test.dart';
import 'package:saleem_app/features/ai_analysis/domain/entities/mri_prediction.dart';

void main() {
  group('MriPrediction.fromJson', () {
    test('reads a flat prediction response', () {
      final prediction = MriPrediction.fromJson(<String, dynamic>{
        'predicted_class': 'Glioma Grade II',
        'confidence': 0.874,
        'threshold': 0.7,
        'accepted': true,
        'probabilities': <String, dynamic>{
          'Glioma Grade II': 0.874,
          'Glioma Grade III': 0.126,
        },
        'processing_time': '1.8s',
      });

      expect(prediction.predictedClass, 'Glioma Grade II');
      expect(prediction.confidence, closeTo(87.4, 0.0001));
      expect(prediction.threshold, closeTo(70, 0.0001));
      expect(prediction.accepted, isTrue);
      expect(prediction.isRejected, isFalse);
      expect(
        prediction.probabilities['Glioma Grade II'],
        closeTo(87.4, 0.0001),
      );
      expect(prediction.extraFields['processing_time'], '1.8s');
      expect(prediction.raw['processing_time'], '1.8s');
    });

    test('reads a nested response and an explicit rejection', () {
      final prediction = MriPrediction.fromJson(<String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'prediction': 'Glioma Grade IV',
          'confidence_score': 55,
          'confidence_threshold': 70,
          'status': 'rejected',
          'message': 'Confidence below threshold',
        },
      });

      expect(prediction.predictedClass, 'Glioma Grade IV');
      expect(prediction.confidence, 55);
      expect(prediction.threshold, 70);
      expect(prediction.accepted, isFalse);
      expect(prediction.isRejected, isTrue);
      expect(prediction.message, 'Confidence below threshold');
      expect(prediction.extraFields['success'], 'true');
    });

    test('keeps the raw response exactly as received', () {
      final json = <String, dynamic>{
        'prediction': 'Glioma Grade III',
        'confidence': 91.2,
        'inference_ms': 812,
        'note': 'Research output only',
      };
      final prediction = MriPrediction.fromJson(json);

      expect(prediction.raw, equals(json));
      expect(prediction.extraFields['inference_ms'], '812');
      expect(prediction.message, 'Research output only');
    });

    test('throws when no prediction field is recognizable', () {
      expect(
        () => MriPrediction.fromJson(<String, dynamic>{'foo': 'bar'}),
        throwsFormatException,
      );
    });

    test('throws for an empty response', () {
      expect(
        () => MriPrediction.fromJson(<String, dynamic>{}),
        throwsFormatException,
      );
    });
  });
}
