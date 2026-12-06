/// Typed, best-effort adapter for the live Brain MRI API response.
///
/// The successful response schema could not be observed during integration:
/// the deployed `/predict` endpoint returned HTTP 500 for every valid MRI
/// sample that was tried. Therefore this model does not assume a fixed field
/// layout. It reads only fields that are actually present, keeps the complete
/// raw JSON, and never invents a class, confidence, or decision.
class MriPrediction {
  const MriPrediction({
    this.predictedClass,
    this.confidence,
    this.accepted,
    this.threshold,
    this.probabilities = const <String, double>{},
    this.message,
    this.extraFields = const <String, String>{},
    required this.raw,
  });

  /// Class/grade label as returned by the backend, if one was present.
  final String? predictedClass;

  /// Confidence as a percentage in the 0–100 range, if present.
  final double? confidence;

  /// Whether the response explicitly accepted the prediction. Null means the
  /// backend did not expose an acceptance decision.
  final bool? accepted;

  /// The backend's confidence threshold as a percentage, if present.
  final double? threshold;

  /// Per-class probabilities as percentages, when the backend returned them.
  final Map<String, double> probabilities;

  /// A server-provided message, note, or rejection/uncertainty explanation.
  final String? message;

  /// Other scalar fields that were actually returned but are not part of the
  /// known prediction fields above. Displayed verbatim; never synthesized.
  final Map<String, String> extraFields;

  /// The full decoded JSON response, retained for transparent display.
  final Map<String, dynamic> raw;

  bool get hasRecognizedPrediction =>
      predictedClass != null || confidence != null || probabilities.isNotEmpty;

  bool get isRejected =>
      accepted == false ||
      (threshold != null && confidence != null && confidence! < threshold!);

  factory MriPrediction.fromJson(Map<String, dynamic> json) {
    if (json.isEmpty) {
      throw const FormatException('Empty prediction response.');
    }

    final source = _sourceMap(json);
    final lower = <String, dynamic>{
      for (final entry in source.entries) entry.key.toLowerCase(): entry.value,
    };
    final root = <String, dynamic>{
      for (final entry in json.entries) entry.key.toLowerCase(): entry.value,
    };

    final predictedClass = _stringValue(
      _first(lower, _classKeys) ?? _first(root, _classKeys),
    );
    final confidence = _percentValue(
      _numberValue(
        _first(lower, _confidenceKeys) ?? _first(root, _confidenceKeys),
      ),
    );
    final threshold = _percentValue(
      _numberValue(
        _first(lower, _thresholdKeys) ?? _first(root, _thresholdKeys),
      ),
    );

    final rawAccepted = _boolValue(
      _first(lower, _acceptedKeys) ?? _first(root, _acceptedKeys),
    );
    final rawRejected = _boolValue(
      _first(lower, _rejectedKeys) ?? _first(root, _rejectedKeys),
    );
    var accepted = rawAccepted;
    if (accepted == null && rawRejected != null) accepted = !rawRejected;
    accepted ??= _decisionFromStatus(
      _stringValue(_first(lower, _decisionKeys) ?? _first(root, _decisionKeys)),
    );

    final probabilities =
        _probabilitiesValue(
          _first(lower, _probabilityKeys) ?? _first(root, _probabilityKeys),
        ) ??
        const <String, double>{};

    final message = _stringValue(
      _first(lower, _messageKeys) ?? _first(root, _messageKeys),
    );

    final extra = <String, String>{};
    _collectExtraFields(json, extra, const <String>{});
    if (!identical(source, json)) {
      _collectExtraFields(source, extra, const <String>{});
    }
    extra.removeWhere((key, value) => value.trim().isEmpty);

    if (predictedClass == null &&
        confidence == null &&
        threshold == null &&
        probabilities.isEmpty &&
        message == null &&
        accepted == null) {
      throw const FormatException(
        'Response does not contain recognizable prediction fields.',
      );
    }

    return MriPrediction(
      predictedClass: predictedClass,
      confidence: confidence,
      accepted: accepted,
      threshold: threshold,
      probabilities: probabilities,
      message: message,
      extraFields: Map<String, String>.unmodifiable(extra),
      raw: Map<String, dynamic>.unmodifiable(json),
    );
  }

  static Map<String, dynamic> _sourceMap(Map<String, dynamic> json) {
    for (final key in const <String>['data', 'result', 'payload', 'response']) {
      final value = json[key];
      if (value is Map) {
        final map = Map<String, dynamic>.from(value);
        final lower = map.keys.map((k) => k.toLowerCase()).toSet();
        if (lower.any(_allKnownKeys.contains)) return map;
      }
    }
    return json;
  }

  static void _collectExtraFields(
    Map<String, dynamic> map,
    Map<String, String> target,
    Set<String> skipped,
  ) {
    for (final entry in map.entries) {
      final key = entry.key;
      final lower = key.toLowerCase();
      if (_allKnownKeys.contains(lower) || skipped.contains(lower)) continue;
      final value = entry.value;
      if (value is String) {
        if (value.trim().isNotEmpty) target[key] = value.trim();
      } else if (value is num || value is bool) {
        target[key] = value.toString();
      }
    }
  }

  static Object? _first(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value != null) return value;
    }
    return null;
  }

  static String? _stringValue(Object? value) {
    if (value is String) {
      final text = value.trim();
      return text.isEmpty ? null : text;
    }
    if (value is num || value is bool) return value.toString();
    return null;
  }

  static double? _numberValue(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static bool? _boolValue(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      switch (value.trim().toLowerCase()) {
        case 'true':
        case 'yes':
        case 'accepted':
        case 'confident':
        case '1':
          return true;
        case 'false':
        case 'no':
        case 'rejected':
        case 'uncertain':
        case 'low_confidence':
        case '0':
          return false;
      }
    }
    return null;
  }

  static double? _percentValue(double? value) {
    if (value == null || value.isNaN || value.isInfinite) return null;
    final percent = value <= 1 ? value * 100 : value;
    return percent.clamp(0, 100).toDouble();
  }

  static bool? _decisionFromStatus(String? status) {
    if (status == null) return null;
    final text = status.toLowerCase();
    if (text.contains('reject') ||
        text.contains('uncertain') ||
        text.contains('low_confidence') ||
        text.contains('low confidence')) {
      return false;
    }
    if (text.contains('accept') || text.contains('confident')) return true;
    return null;
  }

  static Map<String, double>? _probabilitiesValue(Object? value) {
    if (value is! Map) return null;
    final values = <String, double>{};
    for (final entry in value.entries) {
      final number = _numberValue(entry.value);
      if (number == null) continue;
      values[entry.key.toString()] = number;
    }
    if (values.isEmpty) return null;
    final allFractions = values.values.every((v) => v >= 0 && v <= 1.0000001);
    if (allFractions) {
      return <String, double>{
        for (final entry in values.entries)
          entry.key: (entry.value * 100).clamp(0, 100).toDouble(),
      };
    }
    return <String, double>{
      for (final entry in values.entries)
        entry.key: entry.value.clamp(0, 100).toDouble(),
    };
  }

  static const List<String> _classKeys = <String>[
    'prediction',
    'predicted_class',
    'predictedclass',
    'predicted_label',
    'class',
    'label',
    'grade',
    'tumor_grade',
    'tumor_type',
    'diagnosis',
    'result_label',
  ];

  static const List<String> _confidenceKeys = <String>[
    'confidence',
    'probability',
    'score',
    'confidence_score',
    'prediction_confidence',
    'probability_score',
  ];

  static const List<String> _thresholdKeys = <String>[
    'threshold',
    'confidence_threshold',
    'min_confidence',
    'decision_threshold',
  ];

  static const List<String> _acceptedKeys = <String>[
    'accepted',
    'is_accepted',
    'is_confident',
    'confident',
    'within_threshold',
    'passes_threshold',
  ];

  static const List<String> _rejectedKeys = <String>[
    'rejected',
    'is_rejected',
    'below_threshold',
  ];

  static const List<String> _probabilityKeys = <String>[
    'probabilities',
    'all_probabilities',
    'class_probabilities',
    'class_scores',
    'scores',
    'probability_map',
    'predictions',
  ];

  static const List<String> _messageKeys = <String>[
    'message',
    'note',
    'detail',
    'disclaimer',
    'explanation',
    'reason',
  ];

  static const List<String> _decisionKeys = <String>['status', 'decision'];

  static const Set<String> _allKnownKeys = <String>{
    ..._classKeys,
    ..._confidenceKeys,
    ..._thresholdKeys,
    ..._acceptedKeys,
    ..._rejectedKeys,
    ..._probabilityKeys,
    ..._messageKeys,
    ..._decisionKeys,
  };
}
