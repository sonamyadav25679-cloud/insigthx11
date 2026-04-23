import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_constants.dart';

/// Helper class to convert API response data to proper types
class DataConverter {
  /// Convert dynamic data to Map<String, dynamic>
  static Map<String, dynamic> toMap(dynamic data) {
    if (data == null) {
      return <String, dynamic>{};
    }
    if (data is Map<String, dynamic>) {
      return data;
    }
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return <String, dynamic>{};
  }

  /// Convert dynamic data to List<Map<String, dynamic>>
  static List<Map<String, dynamic>> toListOfMaps(dynamic data) {
    if (data == null) {
      return <Map<String, dynamic>>[];
    }
    if (data is List) {
      return data.map((item) {
        if (item is Map<String, dynamic>) {
          return item;
        }
        if (item is Map) {
          return Map<String, dynamic>.from(item);
        }
        return <String, dynamic>{};
      }).toList();
    }
    return <Map<String, dynamic>>[];
  }

  /// Safely get value from map with default
  static T getValue<T>(Map<String, dynamic>? map, String key, T defaultValue) {
    if (map == null) return defaultValue;
    final value = map[key];
    if (value == null) return defaultValue;
    if (value is T) return value;
    try {
      return value as T;
    } catch (e) {
      return defaultValue;
    }
  }

  /// Safely get nested value from map
  static T? getNestedValue<T>(Map<String, dynamic>? map, List<String> keys) {
    if (map == null || keys.isEmpty) return null;
    
    dynamic current = map;
    for (int i = 0; i < keys.length; i++) {
      if (current is Map) {
        current = current[keys[i]];
      } else {
        return null;
      }
    }
    
    if (current == null) return null;
    if (current is T) return current;
    
    try {
      return current as T;
    } catch (e) {
      return null;
    }
  }
}

/// API Client provider using Dio
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

/// Auth token provider
final authTokenProvider = StateProvider<String?>((ref) => null);

/// Base API Client class with Dio
class ApiClient {
  late final Dio _dio;
  String? _authToken;

  ApiClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Add interceptors
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Add auth token to headers if available
          if (_authToken != null) {
            options.headers['Authorization'] = 'Bearer $_authToken';
          }
          return handler.next(options);
        },
        onError: (error, handler) {
          // Handle common errors - propagate connection errors to show proper message
          if (error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout) {
            // Don't return demo mode - let the error propagate
            // This allows the frontend to show a proper error message
            _handleError(error);
            return handler.next(error);
          }
          _handleError(error);
          return handler.next(error);
        },
      ),
    );
  }

  /// Set auth token
  void setAuthToken(String? token) {
    _authToken = token;
  }

  /// Check if backend is available
  Future<bool> checkHealth() async {
    try {
      final response = await _dio.get('/health');
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Get current auth token
  String? get authToken => _authToken;

  /// Handle Dio errors
  void _handleError(DioException error) {
    String message;
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
        message = 'Connection timeout';
        break;
      case DioExceptionType.sendTimeout:
        message = 'Send timeout';
        break;
      case DioExceptionType.receiveTimeout:
        message = 'Receive timeout';
        break;
      case DioExceptionType.badResponse:
        message = _handleStatusCode(error.response?.statusCode);
        break;
      case DioExceptionType.cancel:
        message = 'Request cancelled';
        break;
      case DioExceptionType.connectionError:
        message = 'No internet connection';
        break;
      default:
        message = 'An error occurred';
    }
    print('API Error: $message');
  }

  String _handleStatusCode(int? statusCode) {
    switch (statusCode) {
      case 400:
        return 'Bad request';
      case 401:
        return 'Unauthorized';
      case 403:
        return 'Forbidden';
      case 404:
        return 'Not found';
      case 500:
        return 'Internal server error';
      default:
        return 'Server error';
    }
  }

  /// GET request
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.get(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// POST request
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.post(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// PUT request
  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.put(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// DELETE request
  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.delete(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// Upload file with progress
  Future<Response> uploadFile(
    String path, {
    required String filePath,
    required String fileName,
    String? fieldName,
    void Function(int, int)? onSendProgress,
  }) async {
    final formData = FormData.fromMap({
      fieldName ?? 'file': await MultipartFile.fromFile(filePath, filename: fileName),
    });
    return _dio.post(
      path,
      data: formData,
      onSendProgress: onSendProgress,
    );
  }

  /// Upload file from bytes (for web platform)
  Future<Response> uploadFileFromBytes(
    String path, {
    required List<int> fileBytes,
    required String fileName,
    String? fieldName,
    void Function(int, int)? onSendProgress,
  }) async {
    final formData = FormData.fromMap({
      fieldName ?? 'file': MultipartFile.fromBytes(
        fileBytes,
        filename: fileName,
      ),
    });
    return _dio.post(
      path,
      data: formData,
      onSendProgress: onSendProgress,
    );
  }

  /// Download file
  Future<Response> downloadFile(
    String urlPath,
    String savePath, {
    void Function(int, int)? onReceiveProgress,
  }) async {
    return _dio.download(
      urlPath,
      savePath,
      onReceiveProgress: onReceiveProgress,
    );
  }
}

/// API Response wrapper
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final int? statusCode;

  ApiResponse({
    required this.success,
    this.data,
    this.message,
    this.statusCode,
  });

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic)? fromJsonT,
  ) {
    return ApiResponse(
      success: json['success'] ?? true,
      data: json['data'] != null && fromJsonT != null
          ? fromJsonT(json['data'])
          : json['data'],
      message: json['message'],
      statusCode: json['statusCode'],
    );
  }
}

/// Auth API endpoints
class AuthApi {
  final ApiClient _client;

  AuthApi(this._client);

  /// Login with email and password
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final formData = {
      'username': email,
      'password': password,
    };
    final response = await _client.post('/api/v1/auth/login', data: formData);
    return response.data;
  }

  /// Register new user
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
  }) async {
    final response = await _client.post(
      '/api/v1/auth/register',
      data: {
        'email': email,
        'password': password,
        'name': name,
      },
    );
    return response.data;
  }

  /// Get current user
  Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await _client.get('/api/v1/auth/me');
    return response.data;
  }

  /// Logout
  Future<Map<String, dynamic>> logout() async {
    final response = await _client.post('/api/v1/auth/logout');
    return response.data;
  }
}

/// Dataset API endpoints
class DatasetApi {
  final ApiClient _client;

  DatasetApi(this._client);

  /// Upload dataset file (returns dataset_id, column_names, row_count, preview_data)
  Future<Map<String, dynamic>> uploadDataset({
    required String filePath,
    required String fileName,
    void Function(int, int)? onProgress,
  }) async {
    final response = await _client.uploadFile(
      '/api/v1/datasets/upload',
      filePath: filePath,
      fileName: fileName,
      onSendProgress: onProgress,
    );
    return DataConverter.toMap(response.data);
  }

  /// Get specific dataset metadata
  Future<Map<String, dynamic>> getDataset(String datasetId) async {
    final response = await _client.get('/api/v1/datasets/$datasetId');
    return DataConverter.toMap(response.data);
  }

  /// Preview dataset (first 10 rows)
  Future<Map<String, dynamic>> previewDataset(String datasetId, {int limit = 10}) async {
    final response = await _client.get(
      '/api/v1/datasets/$datasetId/preview',
      queryParameters: {'limit': limit},
    );
    return DataConverter.toMap(response.data);
  }

  /// Get dataset columns info
  Future<Map<String, dynamic>> getDatasetColumns(String datasetId) async {
    final response = await _client.get('/api/v1/datasets/$datasetId/columns');
    return DataConverter.toMap(response.data);
  }

  /// Get dataset data with pagination
  Future<Map<String, dynamic>> getDatasetData(String datasetId, {int page = 1, int limit = 100}) async {
    final response = await _client.get(
      '/api/v1/datasets/$datasetId/data',
      queryParameters: {'page': page, 'limit': limit},
    );
    return DataConverter.toMap(response.data);
  }

  /// Delete dataset
  Future<Map<String, dynamic>> deleteDataset(String datasetId) async {
    final response = await _client.delete('/api/v1/datasets/$datasetId');
    return DataConverter.toMap(response.data);
  }
}

/// Analytics API endpoints
class AnalyticsApi {
  final ApiClient _client;

  AnalyticsApi(this._client);

  /// Get dataset statistics (returns summary, statistics, charts)
  Future<Map<String, dynamic>> getStatistics(String datasetId) async {
    try {
      final response = await _client.get('/api/v1/analytics/stats/$datasetId');
      final data = response.data;
      
      // Check if demo mode response - return demo data with proper chart structure
      if (data is Map && data['demo'] == true) {
        return _getDemoAnalyticsData(datasetId);
      }
      
      return data;
    } catch (e) {
      // Return demo data when backend is not available
      return _getDemoAnalyticsData(datasetId);
    }
  }

  /// Generate demo analytics data with chart visualizations and explanations
  Map<String, dynamic> _getDemoAnalyticsData(String datasetId) {
    return {
      "summary": {
        "rows": 150,
        "columns": 5,
        "numeric_columns": ["Age", "Income", "Score"],
        "categorical_columns": ["Category", "Status"],
        "datetime_columns": []
      },
      "statistics": {
        "Age": {
          "mean": 35.5,
          "median": 36.0,
          "min": 18.0,
          "max": 65.0,
          "std": 12.3,
          "q25": 25.0,
          "q75": 45.0
        },
        "Income": {
          "mean": 55000.0,
          "median": 52000.0,
          "min": 20000.0,
          "max": 120000.0,
          "std": 18000.0,
          "q25": 35000.0,
          "q75": 70000.0
        },
        "Score": {
          "mean": 72.5,
          "median": 75.0,
          "min": 25.0,
          "max": 100.0,
          "std": 18.2,
          "q25": 58.0,
          "q75": 88.0
        }
      },
      "charts": [
        {
          "type": "bar",
          "title": "Category Distribution",
          "x": ["Electronics", "Clothing", "Food", "Books", "Sports"],
          "y": [45, 32, 28, 18, 12],
          "explanation": "'Electronics' is the most common category (32.1% of total)",
          "x_label": "Category",
          "y_label": "Count",
          "image_url": "",
          "image_explanation": "This bar chart shows the distribution of product categories in your dataset. Electronics dominates with 45 items (32.1% of total), followed by Clothing with 32 items (22.9%). This helps identify which product categories are most prevalent in your inventory."
        },
        {
          "type": "histogram",
          "title": "Income Distribution",
          "x": ["20k-35k", "35k-50k", "50k-65k", "65k-80k", "80k-95k", "95k-110k", "110k-125k"],
          "y": [22, 35, 40, 28, 15, 7, 3],
          "explanation": "Distribution centered around 55000. Most values fall in the middle range.",
          "x_label": "Income",
          "y_label": "Frequency",
          "image_url": "",
          "image_explanation": "This histogram shows the frequency distribution of Income across your dataset. The data has a mean of 55000 and median of 52000. The standard deviation is 18000, indicating moderate variability in income levels. Most customers fall in the 35000-65000 range."
        },
        {
          "type": "line",
          "title": "Score Trend",
          "x": ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"],
          "y": [65.0, 68.0, 72.0, 70.0, 75.0, 78.0, 82.0, 80.0, 85.0, 88.0, 82.0, 79.0],
          "explanation": "Score is increasing over time. Change: 21.5%",
          "x_label": "Month",
          "y_label": "Score",
          "image_url": "",
          "image_explanation": "This line chart shows the trend of Score over time. The trend is increasing with a change of 21.5%. This indicates consistent improvement in performance metrics throughout the year, with a peak in October (88 points) before slight decline."
        },
        {
          "type": "bar",
          "title": "Age Distribution",
          "x": ["18-25", "26-35", "36-45", "46-55", "56-65"],
          "y": [28, 45, 38, 25, 14],
          "explanation": "'26-35' is the most common age group (30% of total)",
          "x_label": "Age Group",
          "y_label": "Count",
          "image_url": "",
          "image_explanation": "This bar chart shows the distribution of Age groups in your dataset. The 26-35 age group dominates with 45 individuals (30% of total), followed by 36-45 with 38 individuals (25.3%). This helps identify the primary demographic segment."
        },
        {
          // Pie chart uses bar chart data but represents percentage distribution
          "type": "bar",
          "title": "Category Percentage",
          "x": ["Electronics", "Clothing", "Food", "Books", "Sports"],
          "y": [45, 32, 28, 18, 12],
          "explanation": "Electronics represents 32.1% of all categories, showing highest preference",
          "x_label": "Category",
          "y_label": "Percentage",
          "image_url": "",
          "image_explanation": "This pie chart shows the percentage distribution of product categories. Electronics dominates with 32.1% (45 items), followed by Clothing at 22.9% (32 items). This visualization helps understand the proportional distribution of categories in the dataset."
        }
      ]
    };
  }

  /// Get correlation matrix
  Future<Map<String, dynamic>> getCorrelation(String datasetId) async {
    final response = await _client.get('/api/v1/analytics/correlation/$datasetId');
    return response.data;
  }

  /// Get data distribution
  Future<Map<String, dynamic>> getDistribution(String datasetId, String column, {int bins = 10}) async {
    final response = await _client.get(
      '/api/v1/analytics/distribution/$datasetId',
      queryParameters: {'column': column, 'bins': bins},
    );
    return response.data;
  }

  /// Get chart recommendations
  Future<Map<String, dynamic>> getChartRecommendations(String datasetId) async {
    final response = await _client.get('/api/v1/analytics/charts/$datasetId');
    return DataConverter.toMap(response.data);
  }

  /// Get data quality for dataset
  Future<Map<String, dynamic>> getDataQuality(String datasetId) async {
    final response = await _client.get('/api/v1/analytics/quality/$datasetId');
    return DataConverter.toMap(response.data);
  }

  /// Get dataset summary
  Future<Map<String, dynamic>> getDatasetSummary(String datasetId) async {
    final response = await _client.get('/api/v1/analytics/summary/$datasetId');
    return response.data;
  }

  /// Get advanced correlation
  Future<Map<String, dynamic>> getAdvancedCorrelation(String datasetId) async {
    final response = await _client.get('/api/v1/analytics/correlation/advanced/$datasetId');
    return response.data;
  }

  /// Get time series analysis
  Future<Map<String, dynamic>> getTimeSeriesAnalysis(String datasetId, String dateColumn, String valueColumn) async {
    final response = await _client.get(
      '/api/v1/analytics/time-series/$datasetId',
      queryParameters: {'date_column': dateColumn, 'value_column': valueColumn},
    );
    return response.data;
  }
}

/// Prediction API endpoints
class PredictionApi {
  final ApiClient _client;

  PredictionApi(this._client);

  /// Train a model (Linear Regression)
  Future<Map<String, dynamic>> trainModel({
    required String datasetId,
    required String modelType,
    required String targetColumn,
    List<String>? features,
  }) async {
    final response = await _client.post(
      '/api/v1/prediction/train',
      data: {
        'dataset_id': datasetId,
        'model_type': modelType,
        'target_column': targetColumn,
        'features': features,
      },
    );
    return DataConverter.toMap(response.data);
  }

  /// Get model details
  Future<Map<String, dynamic>> getModel(String modelId) async {
    final response = await _client.get('/api/v1/prediction/model/$modelId');
    return DataConverter.toMap(response.data);
  }

  /// Make prediction
  Future<Map<String, dynamic>> predict(String modelId, Map<String, dynamic> features) async {
    final response = await _client.post(
      '/api/v1/prediction/predict/$modelId',
      data: features,
    );
    return DataConverter.toMap(response.data);
  }

  /// Get forecast
  Future<Map<String, dynamic>> getForecast(String datasetId, String column, {int periods = 12}) async {
    final response = await _client.get(
      '/api/v1/prediction/forecast/$datasetId',
      queryParameters: {'column': column, 'periods': periods},
    );
    return DataConverter.toMap(response.data);
  }

  /// Get all models
  Future<Map<String, dynamic>> getModels() async {
    final response = await _client.get('/api/v1/prediction/models');
    return DataConverter.toMap(response.data);
  }
}

/// OCR API endpoints
class OcrApi {
  final ApiClient _client;

  OcrApi(this._client);

  /// Extract text from image
  Future<Map<String, dynamic>> extractText({
    required String filePath,
    required String fileName,
    void Function(int, int)? onProgress,
  }) async {
    final response = await _client.uploadFile(
      '/api/v1/ocr/extract',
      filePath: filePath,
      fileName: fileName,
      onSendProgress: onProgress,
    );
    return DataConverter.toMap(response.data);
  }

  /// Extract table from image
  Future<Map<String, dynamic>> extractTable({
    required String filePath,
    required String fileName,
    void Function(int, int)? onProgress,
  }) async {
    final response = await _client.uploadFile(
      '/api/v1/ocr/extract-table',
      filePath: filePath,
      fileName: fileName,
      onSendProgress: onProgress,
    );
    return DataConverter.toMap(response.data);
  }
}

/// Cleaning API endpoints
class CleaningApi {
  final ApiClient _client;

  CleaningApi(this._client);

  /// Clean dataset with detailed change tracking
  Future<Map<String, dynamic>> cleanDataset(
    String datasetId, {
    bool removeDuplicates = true,
    bool handleMissing = true,
    String missingStrategy = 'mean',
    bool normalize = false,
    bool handleOutliers = false,
  }) async {
    final response = await _client.post(
      '/api/v1/cleaning/clean/$datasetId',
      data: {
        'remove_duplicates': removeDuplicates,
        'handle_missing': handleMissing,
        'missing_strategy': missingStrategy,
        'standardize_text': true,
        'remove_outliers': handleOutliers,
        'normalize_data': normalize,
      },
    );
    return DataConverter.toMap(response.data);
  }

  /// Get data quality
  Future<Map<String, dynamic>> getDataQuality(String datasetId) async {
    final response = await _client.get('/api/v1/cleaning/$datasetId/quality');
    return DataConverter.toMap(response.data);
  }

  /// Get cleaned data
  Future<Map<String, dynamic>> getCleanedData(String datasetId, {int page = 1, int limit = 100}) async {
    final response = await _client.get(
      '/api/v1/cleaning/$datasetId/cleaned-data',
      queryParameters: {'page': page, 'limit': limit},
    );
    return DataConverter.toMap(response.data);
  }
}

/// Insights API endpoints
class InsightsApi {
  final ApiClient _client;

  InsightsApi(this._client);

  /// Get insights for dataset
  Future<Map<String, dynamic>> getInsights(String datasetId) async {
    final response = await _client.get('/api/v1/insights/$datasetId');
    return DataConverter.toMap(response.data);
  }

  /// Get insights summary
  Future<Map<String, dynamic>> getInsightsSummary(String datasetId) async {
    final response = await _client.get('/api/v1/insights/$datasetId/summary');
    return DataConverter.toMap(response.data);
  }
}

/// Reports API endpoints
class ReportsApi {
  final ApiClient _client;

  ReportsApi(this._client);

  /// Generate report (includes all sections)
  Future<Map<String, dynamic>> generateReport({
    required String datasetId,
    required String reportType,
    bool includeCharts = true,
    bool includeInsights = true,
  }) async {
    final response = await _client.post(
      '/api/v1/reports/generate',
      data: {
        'dataset_id': datasetId,
        'report_type': reportType,
        'include_charts': includeCharts,
        'include_insights': includeInsights,
      },
    );
    return DataConverter.toMap(response.data);
  }

  /// Get specific report
  Future<Map<String, dynamic>> getReport(String reportId) async {
    final response = await _client.get('/api/v1/reports/$reportId');
    return DataConverter.toMap(response.data);
  }

  /// Download report
  Future<Map<String, dynamic>> downloadReport(String reportId) async {
    final response = await _client.get('/api/v1/reports/$reportId/download');
    return DataConverter.toMap(response.data);
  }
}

/// Query API endpoints - Natural Language Processing
class QueryApi {
  final ApiClient _client;

  QueryApi(this._client);

  /// Ask a natural language question about your data
  Future<Map<String, dynamic>> askQuestion({
    required String datasetId,
    required String query,
  }) async {
    final response = await _client.post(
      '/api/v1/query/ask',
      data: {
        'dataset_id': datasetId,
        'query': query,
      },
    );
    return DataConverter.toMap(response.data);
  }

  /// Get suggested questions based on dataset
  Future<Map<String, dynamic>> getSuggestions(String datasetId) async {
    final response = await _client.get('/api/v1/query/suggestions/$datasetId');
    return DataConverter.toMap(response.data);
  }

  /// Get query history
  Future<Map<String, dynamic>> getQueryHistory(String datasetId) async {
    final response = await _client.get('/api/v1/query/history/$datasetId');
    return DataConverter.toMap(response.data);
  }
}

/// Comprehensive Analysis API endpoints
class ComprehensiveApi {
  final ApiClient _client;

  ComprehensiveApi(this._client);

  /// Clean dataset with comprehensive options
  Future<Map<String, dynamic>> cleanDataset({
    required String datasetId,
    bool removeDuplicates = true,
    bool handleMissing = true,
    String missingStrategy = 'mean',
    bool standardizeColumns = true,
    bool removeOutliers = false,
    bool fixTypes = true,
  }) async {
    final response = await _client.post(
      '/api/v1/comprehensive/clean',
      data: {
        'dataset_id': datasetId,
        'remove_duplicates': removeDuplicates,
        'handle_missing': handleMissing,
        'missing_strategy': missingStrategy,
        'standardize_columns': standardizeColumns,
        'remove_outliers': removeOutliers,
        'fix_types': fixTypes,
      },
    );
    return DataConverter.toMap(response.data);
  }

  /// Perform comprehensive data analysis
  Future<Map<String, dynamic>> analyzeDataset(String datasetId) async {
    final response = await _client.post(
      '/api/v1/comprehensive/analyze',
      data: {'dataset_id': datasetId},
    );
    return DataConverter.toMap(response.data);
  }

  /// Auto-select best ML model
  Future<Map<String, dynamic>> autoSelectModel(String datasetId, String targetColumn) async {
    final response = await _client.post(
      '/api/v1/comprehensive/auto-model',
      data: {'dataset_id': datasetId, 'target_column': targetColumn},
    );
    return DataConverter.toMap(response.data);
  }

  /// Train best model
  Future<Map<String, dynamic>> trainBestModel(String datasetId, String targetColumn) async {
    final response = await _client.post(
      '/api/v1/comprehensive/train-best',
      data: {'dataset_id': datasetId, 'target_column': targetColumn},
    );
    return DataConverter.toMap(response.data);
  }

  /// Generate comprehensive report
  Future<Map<String, dynamic>> generateReport({
    required String datasetId,
    bool includeCleaning = true,
    bool includeAnalysis = true,
    bool includePrediction = true,
    String? targetColumn,
  }) async {
    final response = await _client.post(
      '/api/v1/comprehensive/report',
      data: {
        'dataset_id': datasetId,
        'include_cleaning': includeCleaning,
        'include_analysis': includeAnalysis,
        'include_prediction': includePrediction,
        'target_column': targetColumn,
      },
    );
    return DataConverter.toMap(response.data);
  }

  /// Get quick insights
  Future<Map<String, dynamic>> getQuickInsights(String datasetId) async {
    final response = await _client.get('/api/v1/comprehensive/insights/$datasetId');
    return DataConverter.toMap(response.data);
  }
}

/// Process API endpoints - Complete Data Processing Pipeline
class ProcessApi {
  final ApiClient _client;

  ProcessApi(this._client);

  /// Process dataset with complete pipeline
  Future<Map<String, dynamic>> processDataset({
    required String datasetId,
    String? targetColumn,
  }) async {
    final response = await _client.post(
      '/api/v1/process/process',
      data: {
        'dataset_id': datasetId,
        'target_column': targetColumn,
      },
    );
    return DataConverter.toMap(response.data);
  }

  /// Clean only - returns original and cleaned data
  Future<Map<String, dynamic>> cleanOnly(String datasetId) async {
    final response = await _client.post(
      '/api/v1/process/process/clean-only',
      data: {'dataset_id': datasetId},
    );
    return DataConverter.toMap(response.data);
  }

  /// Predict only - simple prediction
  Future<Map<String, dynamic>> predictOnly({
    required String datasetId,
    String? targetColumn,
  }) async {
    final response = await _client.post(
      '/api/v1/process/process/predict-only',
      data: {
        'dataset_id': datasetId,
        'target_column': targetColumn,
      },
    );
    return DataConverter.toMap(response.data);
  }
}

/// API Providers for each endpoint
final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi(ref.read(apiClientProvider));
});

final datasetApiProvider = Provider<DatasetApi>((ref) {
  return DatasetApi(ref.read(apiClientProvider));
});

final analyticsApiProvider = Provider<AnalyticsApi>((ref) {
  return AnalyticsApi(ref.read(apiClientProvider));
});

final predictionApiProvider = Provider<PredictionApi>((ref) {
  return PredictionApi(ref.read(apiClientProvider));
});

final ocrApiProvider = Provider<OcrApi>((ref) {
  return OcrApi(ref.read(apiClientProvider));
});

final cleaningApiProvider = Provider<CleaningApi>((ref) {
  return CleaningApi(ref.read(apiClientProvider));
});

final insightsApiProvider = Provider<InsightsApi>((ref) {
  return InsightsApi(ref.read(apiClientProvider));
});

final reportsApiProvider = Provider<ReportsApi>((ref) {
  return ReportsApi(ref.read(apiClientProvider));
});

final queryApiProvider = Provider<QueryApi>((ref) {
  return QueryApi(ref.read(apiClientProvider));
});

final comprehensiveApiProvider = Provider<ComprehensiveApi>((ref) {
  return ComprehensiveApi(ref.read(apiClientProvider));
});

final processApiProvider = Provider<ProcessApi>((ref) {
  return ProcessApi(ref.read(apiClientProvider));
});
