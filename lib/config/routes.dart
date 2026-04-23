import 'package:flutter/material.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/data_upload/screens/data_upload_screen.dart';
import '../features/ocr/screens/ocr_screen.dart';
import '../features/cleaning/screens/simple_cleaning_screen.dart';
import '../features/prediction/screens/simple_prediction_screen.dart';
import '../features/insights/screens/insights_screen.dart';
import '../features/reports/screens/reports_screen.dart';
import '../features/settings/screens/settings_screen.dart';
import '../features/splash/screens/splash_screen.dart';
import '../features/data_processing/screens/data_processing_screen.dart';
import '../features/analytics/screens/analytics_screen.dart';
import '../features/analytics/screens/analytics_dashboard_screen.dart';

class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String dashboard = '/dashboard';
  static const String dataUpload = '/upload';
  static const String ocr = '/ocr';
  static const String cleaning = '/cleaning';
  static const String analytics = '/analytics';
  static const String analyticsDashboard = '/analytics-dashboard';
  static const String prediction = '/prediction';
  static const String insights = '/insights';
  static const String reports = '/reports';
  static const String settings = '/settings';
  static const String dataProcessing = '/data-processing';

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return MaterialPageRoute(
          builder: (_) => const SimpleSplashScreen(),
        );
      case login:
        return MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        );
      case register:
        return MaterialPageRoute(
          builder: (_) => const RegisterScreen(),
        );
      case dashboard:
        return MaterialPageRoute(
          builder: (_) => const DashboardScreen(),
        );
      case dataUpload:
        return MaterialPageRoute(
          builder: (_) => const DataUploadScreen(),
        );
      case ocr:
        return MaterialPageRoute(
          builder: (_) => const OcrScreen(),
        );
      case cleaning:
        return MaterialPageRoute(
          builder: (_) => const SimpleCleaningScreen(),
        );
      case analytics:
        // Get dataset_id from arguments
        final datasetId = settings.arguments as String?;
        return MaterialPageRoute(
          builder: (_) => AnalyticsScreen(datasetId: datasetId ?? ''),
        );
      case analyticsDashboard:
        return MaterialPageRoute(
          builder: (_) => const AnalyticsDashboardScreen(),
        );
      case prediction:
        return MaterialPageRoute(
          builder: (_) => const SimplePredictionScreen(),
        );
      case insights:
        return MaterialPageRoute(
          builder: (_) => const InsightsScreen(),
        );
      case reports:
        return MaterialPageRoute(
          builder: (_) => const ReportsScreen(),
        );
      case AppRoutes.settings:
        return MaterialPageRoute(
          builder: (_) => const SettingsScreen(),
        );
      case dataProcessing:
        return MaterialPageRoute(
          builder: (_) => const DataProcessingScreen(),
        );
      default:
        return MaterialPageRoute(
          builder: (_) => const Scaffold(
            body: Center(
              child: Text('Route not found'),
            ),
          ),
        );
    }
  }
}
