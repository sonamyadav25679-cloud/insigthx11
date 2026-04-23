import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/constants/app_constants.dart';
import 'config/routes.dart';
import 'features/auth/screens/login_screen.dart';

// Simple initialization state provider
final appInitializedProvider = StateProvider<bool>((ref) => false);

void main() {
  // Suppress debug overflow warnings globally - hides the yellow/black stripe
  if (kDebugMode) {
    FlutterError.onError = (FlutterErrorDetails details) {
      // Only suppress overflow warnings
      if (details.exceptionAsString().contains('overflow')) {
        return;
      }
      FlutterError.presentError(details);
    };
  }
  
  WidgetsFlutterBinding.ensureInitialized();
  
  runApp(
    const ProviderScope(
      child: InsightXApp(),
    ),
  );
}

class InsightXApp extends ConsumerStatefulWidget {
  const InsightXApp({super.key});

  @override
  ConsumerState<InsightXApp> createState() => _InsightXAppState();
}

class _InsightXAppState extends ConsumerState<InsightXApp> {
  @override
  void initState() {
    super.initState();
    // Simulate initialization delay to show splash
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        ref.read(appInitializedProvider.notifier).state = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isInitialized = ref.watch(appInitializedProvider);
    
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      // Show splash screen first, then login
      home: isInitialized ? const LoginScreen() : const SplashScreen(),
      onGenerateRoute: AppRoutes.generateRoute,
    );
  }
}

/// Splash screen widget
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.primaryColor,
              AppTheme.primaryDark,
              Color(0xFF1E40AF),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo Container
                Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(35),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.analytics_rounded,
                    size: 80,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(height: 32),
                const Text(
                  AppConstants.appName,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Predictive Analytics Platform',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white.withOpacity(0.85),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 60),
                SizedBox(
                  width: 50,
                  height: 50,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.white.withOpacity(0.8),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Loading...',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
