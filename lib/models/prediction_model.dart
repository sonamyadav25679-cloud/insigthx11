class PredictionModel {
  final String id;
  final String datasetId;
  final String userId;
  final String modelType;
  final double accuracy;
  final double? mse;
  final double? rmse;
  final double? r2Score;
  final Map<String, dynamic>? metrics;
  final List<Map<String, dynamic>>? predictions;
  final DateTime createdAt;
  final String status;

  PredictionModel({
    required this.id,
    required this.datasetId,
    required this.userId,
    required this.modelType,
    required this.accuracy,
    this.mse,
    this.rmse,
    this.r2Score,
    this.metrics,
    this.predictions,
    required this.createdAt,
    required this.status,
  });

  factory PredictionModel.fromMap(Map<String, dynamic> map) {
    return PredictionModel(
      id: map['id'] ?? '',
      datasetId: map['dataset_id'] ?? '',
      userId: map['user_id'] ?? '',
      modelType: map['model_type'] ?? '',
      accuracy: (map['accuracy'] ?? 0.0).toDouble(),
      mse: map['mse']?.toDouble(),
      rmse: map['rmse']?.toDouble(),
      r2Score: map['r2_score']?.toDouble(),
      metrics: map['metrics'],
      predictions: map['predictions'] != null
          ? List<Map<String, dynamic>>.from(map['predictions'])
          : null,
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'])
          : DateTime.now(),
      status: map['status'] ?? 'pending',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'dataset_id': datasetId,
      'user_id': userId,
      'model_type': modelType,
      'accuracy': accuracy,
      'mse': mse,
      'rmse': rmse,
      'r2_score': r2Score,
      'metrics': metrics,
      'predictions': predictions,
      'created_at': createdAt.toIso8601String(),
      'status': status,
    };
  }

  PredictionModel copyWith({
    String? id,
    String? datasetId,
    String? userId,
    String? modelType,
    double? accuracy,
    double? mse,
    double? rmse,
    double? r2Score,
    Map<String, dynamic>? metrics,
    List<Map<String, dynamic>>? predictions,
    DateTime? createdAt,
    String? status,
  }) {
    return PredictionModel(
      id: id ?? this.id,
      datasetId: datasetId ?? this.datasetId,
      userId: userId ?? this.userId,
      modelType: modelType ?? this.modelType,
      accuracy: accuracy ?? this.accuracy,
      mse: mse ?? this.mse,
      rmse: rmse ?? this.rmse,
      r2Score: r2Score ?? this.r2Score,
      metrics: metrics ?? this.metrics,
      predictions: predictions ?? this.predictions,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
    );
  }

  bool get isCompleted => status == 'completed';
  bool get isPending => status == 'pending';
  bool get isFailed => status == 'failed';

  String get modelTypeLabel {
    switch (modelType) {
      case 'linear_regression':
        return 'Linear Regression';
      case 'logistic_regression':
        return 'Logistic Regression';
      case 'decision_tree':
        return 'Decision Tree';
      case 'time_series':
        return 'Time Series';
      case 'arima':
        return 'ARIMA';
      default:
        return modelType;
    }
  }

  @override
  String toString() {
    return 'PredictionModel(id: $id, modelType: $modelType, accuracy: $accuracy)';
  }
}
