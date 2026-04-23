import 'package:flutter/foundation.dart';

class AppConstants {
  // App Info
  static const String appName = 'InsightX';
  static const String appVersion = '1.0.0';
  static const String appDescription = 'Predictive Analytics Platform';
  
  // API Configuration
  // Use localhost:8000 for web/browser
  // Use 10.0.2.2:8000 for Android emulator (connects to host machine's localhost)
  // Use your computer's IP:8000 for physical device
  static String get baseUrl {
    if (kIsWeb) {
      // For web browser - use localhost
      return 'http://localhost:8000';
    } else {
      // For mobile (Android emulator or device)
      // 10.0.2.2 is the Android emulator's alias for the host machine's localhost
      return 'http://10.0.2.2:8000';
    }
  }
  static const String apiV1 = '/api/v1';
  
  // Storage Keys
  static const String userKey = 'user_data';
  static const String tokenKey = 'auth_token';
  static const String themeKey = 'theme_mode';
  
  // Pagination
  static const int defaultPageSize = 10;
  static const int maxPageSize = 100;
  
  // File Upload
  static const int maxFileSize = 50 * 1024 * 1024; // 50MB
  static const List<String> allowedImageExtensions = ['jpg', 'jpeg', 'png', 'bmp', 'tiff'];
  static const List<String> allowedDocumentExtensions = ['pdf', 'doc', 'docx'];
  static const List<String> allowedDataExtensions = ['csv', 'xlsx', 'xls', 'json'];
  
  // Animation Durations
  static const Duration shortAnimation = Duration(milliseconds: 200);
  static const Duration mediumAnimation = Duration(milliseconds: 400);
  static const Duration longAnimation = Duration(milliseconds: 600);
  
  // Splash Screen Duration
  static const Duration splashDuration = Duration(seconds: 3);
  
  // Validation
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 128;
  static const int minNameLength = 2;
  static const int maxNameLength = 50;
  
  // Data Quality Thresholds
  static const double highQualityThreshold = 0.8;
  static const double mediumQualityThreshold = 0.5;
  static const double lowQualityThreshold = 0.3;
  
  // Chart Settings
  static const int defaultChartAnimationDuration = 1000;
  static const int maxChartDataPoints = 1000;
  
  // Time Series Forecast
  static const int defaultForecastPeriods = 12;
  static const int maxForecastPeriods = 60;
  
  // Cache Duration
  static const Duration dataCacheDuration = Duration(minutes: 5);
  static const Duration authCacheDuration = Duration(hours: 1);
  
  // Role Constants
  static const String roleAdmin = 'admin';
  static const String roleAnalyst = 'analyst';
  static const String roleViewer = 'viewer';
  
  // Dataset Status
  static const String statusPending = 'pending';
  static const String statusProcessing = 'processing';
  static const String statusCompleted = 'completed';
  static const String statusFailed = 'failed';
  
  // Model Types
  static const String modelLinearRegression = 'linear_regression';
  static const String modelLogisticRegression = 'logistic_regression';
  static const String modelDecisionTree = 'decision_tree';
  static const String modelTimeSeries = 'time_series';
  static const String modelArima = 'arima';
  
  // Error Messages
  static const String errorNetwork = 'Network error. Please check your connection.';
  static const String errorServer = 'Server error. Please try again later.';
  static const String errorAuth = 'Authentication failed. Please login again.';
  static const String errorUpload = 'File upload failed. Please try again.';
  static const String errorProcessing = 'Processing failed. Please check your data.';
  static const String errorInvalidFile = 'Invalid file format.';
  static const String errorFileTooLarge = 'File size exceeds limit.';
  
  // Success Messages
  static const String successLogin = 'Login successful!';
  static const String successUpload = 'File uploaded successfully!';
  static const String successProcessing = 'Processing completed!';
  static const String successReport = 'Report generated successfully!';
}
