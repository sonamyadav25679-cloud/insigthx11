import 'package:flutter/material.dart';
import '../widgets/simple_analytics_dashboard.dart';
import '../../prediction/screens/prediction_screen.dart';

/// Analytics Screen - Displays simple analytics dashboard with 3 graph types
class AnalyticsScreen extends StatelessWidget {
  final String datasetId;

  const AnalyticsScreen({
    super.key,
    required this.datasetId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics Dashboard'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          Flexible(
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const PredictionScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.trending_up, size: 18),
              label: const Text('Prediction', overflow: TextOverflow.ellipsis),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SimpleAnalyticsDashboard(
        datasetId: datasetId,
      ),
    );
  }
}
