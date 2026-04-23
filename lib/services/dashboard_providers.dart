import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/dataset_model.dart';
import '../models/prediction_model.dart';
import 'api_client.dart';

/// Dashboard stats model
class DashboardStats {
  final int totalDatasets;
  final int totalPredictions;
  final int totalReports;
  final double averageAccuracy;
  final List<PredictionTrend> predictionTrends;

  DashboardStats({
    required this.totalDatasets,
    required this.totalPredictions,
    required this.totalReports,
    required this.averageAccuracy,
    required this.predictionTrends,
  });

  factory DashboardStats.empty() {
    return DashboardStats(
      totalDatasets: 0,
      totalPredictions: 0,
      totalReports: 0,
      averageAccuracy: 0.0,
      predictionTrends: [],
    );
  }

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      totalDatasets: json['total_datasets'] ?? 0,
      totalPredictions: json['total_predictions'] ?? 0,
      totalReports: json['total_reports'] ?? 0,
      averageAccuracy: (json['average_accuracy'] ?? 0.0).toDouble(),
      predictionTrends: (json['prediction_trends'] as List<dynamic>?)
              ?.map((e) => PredictionTrend.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class PredictionTrend {
  final int month;
  final double value;

  PredictionTrend({required this.month, required this.value});

  factory PredictionTrend.fromJson(Map<String, dynamic> json) {
    return PredictionTrend(
      month: json['month'] ?? 0,
      value: (json['value'] ?? 0.0).toDouble(),
    );
  }
}

final dashboardStatsProvider = FutureProvider<DashboardStats>((ref) async {
  final apiClient = ref.read(apiClientProvider);
  
  try {
    final datasetsResponse = await apiClient.get('/api/v1/datasets/');
    final datasets = datasetsResponse.data['datasets'] as List<dynamic>? ?? [];
    
    final predictionsResponse = await apiClient.get('/api/v1/prediction/models');
    final models = predictionsResponse.data['models'] as List<dynamic>? ?? [];
    
    final reportsResponse = await apiClient.get('/api/v1/reports/');
    final reports = reportsResponse.data as List<dynamic>? ?? [];
    
    double totalAccuracy = 0.0;
    for (final model in models) {
      totalAccuracy += (model['accuracy'] ?? 0.0).toDouble();
    }
    final avgAccuracy = models.isNotEmpty ? totalAccuracy / models.length : 0.0;
    
    List<PredictionTrend> trends = [];
    try {
      final trendsResponse = await apiClient.get('/api/v1/prediction/trends');
      final trendsData = trendsResponse.data['trends'] as List<dynamic>? ?? [];
      trends = trendsData.map((e) => PredictionTrend.fromJson(e)).toList();
    } catch (e) {
      if (models.isNotEmpty) {
        for (int i = 0; i < models.length && i < 6; i++) {
          trends.add(PredictionTrend(
            month: i + 1,
            value: ((models[i]['accuracy'] ?? 0.0) * 100).toDouble(),
          ));
        }
      }
    }
    
    return DashboardStats(
      totalDatasets: datasets.length,
      totalPredictions: models.length,
      totalReports: reports.length,
      averageAccuracy: avgAccuracy,
      predictionTrends: trends,
    );
  } catch (e) {
    print('Error fetching dashboard stats: $e');
    return DashboardStats.empty();
  }
});

final datasetsProvider = FutureProvider<List<DatasetModel>>((ref) async {
  final apiClient = ref.read(apiClientProvider);
  
  try {
    final response = await apiClient.get('/api/v1/datasets/');
    final datasetsList = response.data['datasets'] as List<dynamic>? ?? [];
    
    if (datasetsList.isEmpty) return [];
    
    return datasetsList.map((json) {
      final map = Map<String, dynamic>.from(json);
      map['user_id'] = 'demo-user-123';
      map['file_url'] = '';
      return DatasetModel.fromMap(map);
    }).toList();
  } catch (e) {
    print('Error fetching datasets: $e');
    return [];
  }
});

final predictionsProvider = FutureProvider<List<PredictionModel>>((ref) async {
  final apiClient = ref.read(apiClientProvider);
  
  try {
    final response = await apiClient.get('/api/v1/prediction/models');
    final modelsList = response.data['models'] as List<dynamic>? ?? [];
    
    if (modelsList.isEmpty) return [];
    
    return modelsList.map((json) {
      final map = Map<String, dynamic>.from(json);
      map['dataset_id'] = map['dataset_id'] ?? '1';
      map['user_id'] = 'demo-user-123';
      map['accuracy'] = map['accuracy'] ?? 0.0;
      map['status'] = map['status'] ?? 'completed';
      return PredictionModel.fromMap(map);
    }).toList();
  } catch (e) {
    print('Error fetching predictions: $e');
    return [];
  }
});

final datasetProvider = FutureProvider.family<DatasetModel, String>((ref, datasetId) async {
  final apiClient = ref.read(apiClientProvider);
  
  try {
    final response = await apiClient.get('/api/v1/datasets/$datasetId');
    final map = Map<String, dynamic>.from(response.data);
    map['user_id'] = 'demo-user-123';
    map['file_url'] = '';
    return DatasetModel.fromMap(map);
  } catch (e) {
    print('Error fetching dataset: $e');
    rethrow;
  }
});

class UploadState {
  final double progress;
  final bool isUploading;
  final String? error;
  final DatasetModel? dataset;

  UploadState({
    this.progress = 0.0,
    this.isUploading = false,
    this.error,
    this.dataset,
  });

  UploadState copyWith({
    double? progress,
    bool? isUploading,
    String? error,
    DatasetModel? dataset,
  }) {
    return UploadState(
      progress: progress ?? this.progress,
      isUploading: isUploading ?? this.isUploading,
      error: error,
      dataset: dataset ?? this.dataset,
    );
  }
}

class DatasetUploadNotifier extends StateNotifier<UploadState> {
  final Ref _ref;

  DatasetUploadNotifier(this._ref) : super(UploadState());

  Future<void> uploadDataset({
    required String filePath,
    required String fileName,
  }) async {
    state = UploadState(isUploading: true);

    try {
      final apiClient = _ref.read(apiClientProvider);
      final response = await apiClient.uploadFile(
        '/api/v1/datasets/upload',
        filePath: filePath,
        fileName: fileName,
        onSendProgress: (sent, total) {
          state = state.copyWith(progress: sent / total);
        },
      );

      final data = response.data;
      final dataset = DatasetModel(
        id: data['dataset_id'] ?? '',
        userId: 'demo-user-123',
        name: data['file_name'] ?? fileName,
        type: data['file_type'] ?? 'csv',
        fileUrl: '',
        rowCount: data['rows'] ?? 0,
        columnCount: data['columns'] ?? 0,
        qualityScore: 0.5,
        status: 'uploaded',
        createdAt: DateTime.now(),
        columns: List<String>.from(data['column_names'] ?? []),
        data: List<Map<String, dynamic>>.from(data['preview_data'] ?? []),
      );

      state = UploadState(dataset: dataset, isUploading: false);
      
      _ref.invalidate(datasetsProvider);
    } catch (e) {
      state = UploadState(error: e.toString(), isUploading: false);
    }
  }

  void reset() {
    state = UploadState();
  }
}

final datasetUploadProvider = StateNotifierProvider<DatasetUploadNotifier, UploadState>((ref) {
  return DatasetUploadNotifier(ref);
});

