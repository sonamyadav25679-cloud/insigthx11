import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/api_client.dart';
import '../../../services/dataset_providers.dart';

// Provider for insights data
final insightsProvider = FutureProvider.family<Map<String, dynamic>, String>((ref, datasetId) async {
  final api = ref.read(insightsApiProvider);
  return api.getInsights(datasetId);
});

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDataset = ref.watch(currentDatasetProvider);
    
    if (selectedDataset == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('AI Insights'),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.insights,
                size: 80,
                color: AppTheme.textSecondary.withOpacity(0.5),
              ),
              const SizedBox(height: 24),
              Text(
                'No Dataset Selected',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Upload a dataset to get AI-powered insights',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final insightsAsync = ref.watch(insightsProvider(selectedDataset.id));

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Insights'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(insightsProvider(selectedDataset.id)),
          ),
        ],
      ),
      body: insightsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 48, color: AppTheme.errorColor),
              const SizedBox(height: 16),
              Text('Error loading insights'),
              Text(error.toString(), style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
        data: (insightsData) => _buildInsightsContent(context, insightsData),
      ),
    );
  }

  Widget _buildInsightsContent(BuildContext context, Map<String, dynamic> data) {
    final insights = data['insights'] as List<dynamic>? ?? [];
    final byType = data['by_type'] as Map<String, dynamic>? ?? {};
    final dataQuality = data['data_quality'] as Map<String, dynamic>? ?? {};

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Text(
            'AI-Powered Insights',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Automated analysis and recommendations from your data',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),

          // Summary Cards
          Row(
            children: [
              Expanded(
                child: _SummaryCard(
                  title: 'Total Insights',
                  value: '${data['total_insights'] ?? 0}',
                  icon: Icons.lightbulb,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SummaryCard(
                  title: 'Data Quality',
                  value: '${((dataQuality['score'] ?? 0) * 100).toStringAsFixed(0)}%',
                  icon: Icons.check_circle,
                  color: _getQualityColor(dataQuality['score'] ?? 0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Insights by Type
          if (byType.isNotEmpty) ...[
            Text(
              'Insights by Type',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _TypeChip(
                  label: 'Trends',
                  count: byType['trends'] ?? 0,
                  color: AppTheme.successColor,
                ),
                _TypeChip(
                  label: 'Correlations',
                  count: byType['correlations'] ?? 0,
                  color: AppTheme.primaryColor,
                ),
                _TypeChip(
                  label: 'Warnings',
                  count: byType['warnings'] ?? 0,
                  color: AppTheme.warningColor,
                ),
                _TypeChip(
                  label: 'Predictions',
                  count: byType['predictions'] ?? 0,
                  color: AppTheme.infoColor,
                ),
              ],
            ),
            const SizedBox(height: 32),
          ],

          // Insights List
          Text(
            'Generated Insights',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          if (insights.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Icon(
                      Icons.analytics_outlined,
                      size: 64,
                      color: AppTheme.textSecondary.withOpacity(0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No insights available',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Upload more data to generate insights',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...insights.map((insight) => _InsightCard(
              icon: _getInsightIcon(insight['type'] ?? 'info'),
              title: insight['title'] ?? 'Insight',
              description: insight['description'] ?? '',
              color: _getInsightColor(insight['type'] ?? 'info'),
              type: insight['type'] ?? 'info',
              confidence: insight['confidence'] ?? 0.0,
              impact: insight['impact'] ?? 'low',
            )),
        ],
      ),
    );
  }

  IconData _getInsightIcon(String type) {
    switch (type) {
      case 'trend':
        return Icons.trending_up;
      case 'correlation':
        return Icons.link;
      case 'warning':
        return Icons.warning_amber;
      case 'prediction':
        return Icons.lightbulb;
      case 'pattern':
        return Icons.pattern;
      default:
        return Icons.info;
    }
  }

  Color _getInsightColor(String type) {
    switch (type) {
      case 'trend':
        return AppTheme.successColor;
      case 'correlation':
        return AppTheme.primaryColor;
      case 'warning':
        return AppTheme.warningColor;
      case 'prediction':
        return AppTheme.infoColor;
      case 'pattern':
        return Colors.purple;
      default:
        return AppTheme.textSecondary;
    }
  }

  Color _getQualityColor(double score) {
    if (score >= 0.8) return AppTheme.successColor;
    if (score >= 0.6) return AppTheme.warningColor;
    return AppTheme.errorColor;
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                title,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _TypeChip({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final String type;
  final double confidence;
  final String impact;

  const _InsightCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.type,
    required this.confidence,
    required this.impact,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              type.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        description,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _InfoChip(
                            icon: Icons.speed,
                            label: 'Confidence: ${(confidence * 100).toStringAsFixed(0)}%',
                            color: _getConfidenceColor(confidence),
                          ),
                          _InfoChip(
                            icon: Icons.priority_high,
                            label: 'Impact: $impact',
                            color: _getImpactColor(impact),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getConfidenceColor(double confidence) {
    if (confidence >= 0.8) return AppTheme.successColor;
    if (confidence >= 0.6) return AppTheme.warningColor;
    return AppTheme.errorColor;
  }

  Color _getImpactColor(String impact) {
    switch (impact) {
      case 'high':
        return AppTheme.errorColor;
      case 'medium':
        return AppTheme.warningColor;
      default:
        return AppTheme.successColor;
    }
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
