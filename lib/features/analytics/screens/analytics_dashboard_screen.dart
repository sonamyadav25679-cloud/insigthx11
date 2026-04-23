import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../config/routes.dart';
import '../../../core/constants/app_constants.dart';
import '../../../services/api_client.dart';
import '../../../services/dataset_providers.dart';
import '../widgets/clean_analytics_dashboard.dart';

// Provider for API client
final apiClientProviderForAnalytics = Provider<ApiClient>((ref) {
  return ApiClient();
});

// Provider for analytics data state - uses dataset ID parameter for proper refresh
final analyticsDataProvider = FutureProvider.family<Map<String, dynamic>, String>((ref, datasetId) async {
  if (datasetId.isEmpty) {
    throw Exception('No dataset selected. Please upload a dataset first.');
  }
  
  final apiClient = ref.read(apiClientProviderForAnalytics);
  final analyticsApi = AnalyticsApi(apiClient);
  
  try {
    // Get comprehensive analytics stats
    final stats = await analyticsApi.getStatistics(datasetId);
    return stats;
  } catch (e) {
    throw Exception('Failed to load analytics: ${e.toString()}');
  }
});

// Provider to get the current dataset ID
final currentDatasetIdProvider = Provider<String>((ref) {
  final dataset = ref.watch(currentDatasetProvider);
  return dataset?.id ?? '';
});

class AnalyticsDashboardScreen extends ConsumerStatefulWidget {
  const AnalyticsDashboardScreen({super.key});

  @override
  ConsumerState<AnalyticsDashboardScreen> createState() => _AnalyticsDashboardScreenState();
}

class _AnalyticsDashboardScreenState extends ConsumerState<AnalyticsDashboardScreen> {
  int _selectedView = 0; // 0 = Standard View, 1 = Clean Dashboard

  void _retryLoadData() {
    // Get the current dataset ID and invalidate the provider to trigger a reload
    final datasetId = ref.read(currentDatasetIdProvider);
    ref.invalidate(analyticsDataProvider(datasetId));
  }

  void _navigateToPrediction() {
    Navigator.pushNamed(context, AppRoutes.prediction);
  }

  @override
  Widget build(BuildContext context) {
    // Watch the current dataset ID and pass it to the analytics provider
    final datasetId = ref.watch(currentDatasetIdProvider);
    
    // Show error if no dataset selected
    if (datasetId.isEmpty) {
      return Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: AppTheme.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Analytics Dashboard',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.info_outline,
                    size: 48,
                    color: Colors.orange.shade400,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'No Dataset Selected',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please upload and clean a dataset first to view analytics.',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Go Back'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    final analyticsAsync = ref.watch(analyticsDataProvider(datasetId));
    
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Analytics Dashboard',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.dashboard, size: 18),
                  label: Text('Standard'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.bar_chart, size: 18),
                  label: Text('Charts'),
                ),
              ],
              selected: {_selectedView},
              onSelectionChanged: (Set<int> selection) {
                setState(() {
                  _selectedView = selection.first;
                });
              },
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: _navigateToPrediction,
              icon: const Icon(Icons.trending_up, size: 18),
              label: const Text('Go to Prediction'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
      body: _selectedView == 1
          ? CleanAnalyticsDashboard(datasetId: datasetId)
          : analyticsAsync.when(
              data: (data) => _buildAnalyticsContent(data),
              loading: () => _buildLoadingState(),
              error: (error, stack) => _buildErrorState(error.toString()),
            ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            color: AppTheme.primaryColor,
          ),
          SizedBox(height: 16),
          Text(
            'Loading analytics...',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String errorMessage) {
    // Extract just the error message without the full stack
    String displayMessage = errorMessage;
    if (errorMessage.contains('Exception: ')) {
      displayMessage = errorMessage.split('Exception: ').last;
    }
    
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Error Icon
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red.shade400,
              ),
            ),
            const SizedBox(height: 24),
            
            // Error Message
            const Text(
              'Error loading data',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                displayMessage,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 32),
            
            // Retry Button
            ElevatedButton.icon(
              onPressed: _retryLoadData,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
                elevation: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalyticsContent(Map<String, dynamic> data) {
    // Extract data from API response
    final rows = data['rows'] ?? 0;
    final columns = data['columns'] ?? 0;
    final numericColumns = (data['numeric_columns'] as List<dynamic>?)?.cast<String>() ?? [];
    final categoricalColumns = (data['categorical_columns'] as List<dynamic>?)?.cast<String>() ?? [];
    final statistics = (data['statistics'] as Map<String, dynamic>?) ?? {};
    final charts = (data['charts'] as List<dynamic>?) ?? [];
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 📊 Dataset Overview Card
          _buildOverviewCard(rows, columns, numericColumns, categoricalColumns),
          const SizedBox(height: 20),
          
          // 📈 Statistics for Numeric Columns
          if (statistics.isNotEmpty) ...[
            _buildSectionTitle('Statistical Analysis', Icons.analytics),
            const SizedBox(height: 12),
            ...statistics.entries.map((entry) => _buildStatCard(entry.key, entry.value)),
            const SizedBox(height: 20),
          ],
          
          // 🎨 Auto-Detected Charts
          if (charts.isNotEmpty) ...[
            _buildSectionTitle('Recommended Visualizations', Icons.bar_chart),
            const SizedBox(height: 12),
            ...charts.take(3).map((chart) => _buildChartCard(chart)),
          ],
          
          // 📋 Column Details
          _buildSectionTitle('Column Details', Icons.list),
          const SizedBox(height: 12),
          _buildColumnsCard(numericColumns, categoricalColumns),
        ],
      ),
    );
  }
  
  Widget _buildOverviewCard(int rows, int columns, List<String> numericCols, List<String> categoricalCols) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [AppTheme.primaryColor, AppTheme.primaryDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '📊 Dataset Overview',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildOverviewStat('Rows', rows.toString(), Icons.table_rows),
                _buildOverviewStat('Columns', columns.toString(), Icons.view_column),
                _buildOverviewStat('Numeric', numericCols.length.toString(), Icons.numbers),
                _buildOverviewStat('Categorical', categoricalCols.length.toString(), Icons.category),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildOverviewStat(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
  
  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primaryColor, size: 24),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
  
  Widget _buildStatCard(String columnName, dynamic stats) {
    if (stats is! Map<String, dynamic>) return const SizedBox();
    
    final mean = stats['mean']?.toStringAsFixed(2) ?? 'N/A';
    final median = stats['median']?.toStringAsFixed(2) ?? 'N/A';
    final min = stats['min']?.toStringAsFixed(2) ?? 'N/A';
    final max = stats['max']?.toStringAsFixed(2) ?? 'N/A';
    final std = stats['std']?.toStringAsFixed(2) ?? 'N/A';
    
    final maxVal = double.tryParse(max) ?? 0;
    final minVal = double.tryParse(min) ?? 0;
    final range = maxVal - minVal;
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.numbers, color: Colors.blue.shade700, size: 20),
                ),
                const SizedBox(width: 12),
                Text(
                  columnName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem('Mean', mean),
                _buildStatItem('Median', median),
                _buildStatItem('Std Dev', std),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem('Min', min),
                _buildStatItem('Max', max),
                _buildStatItem('Range', range.toStringAsFixed(2)),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.lightbulb, color: Colors.green.shade700, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _generateInsight(columnName, stats),
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
  
  String _generateInsight(String columnName, Map<String, dynamic> stats) {
    final mean = (stats['mean'] ?? 0).toDouble();
    final median = (stats['median'] ?? 0).toDouble();
    final std = (stats['std'] ?? 0).toDouble();
    
    if (mean > median * 1.5) {
      return 'The distribution is right-skewed. Mean ($mean) is significantly higher than median ($median), indicating potential outliers on the higher end.';
    } else if (median > mean * 1.5) {
      return 'The distribution is left-skewed. Median ($median) is significantly higher than mean ($mean), indicating potential outliers on the lower end.';
    } else if (std > mean * 0.5) {
      return 'High variability in $columnName (std: $std). Values are spread out significantly from the mean.';
    } else {
      return '$columnName shows a relatively normal distribution with moderate variability. Most values cluster around the mean.';
    }
  }
  
  Widget _buildChartCard(dynamic chart) {
    if (chart is! Map<String, dynamic>) return const SizedBox();
    
    final chartType = chart['type'] ?? 'unknown';
    final chartTitle = chart['title'] ?? chart['column'] ?? 'N/A';
    final imageUrl = chart['image_url'];
    final imageExplanation = chart['image_explanation'];
    
    // If we have an actual chart image, display it
    if (imageUrl != null && imageUrl.toString().isNotEmpty) {
      return _buildActualChartCard(chart, imageUrl.toString(), imageExplanation?.toString());
    }
    
    final data = (chart['data'] as Map<String, dynamic>?) ?? {};
    
    IconData icon;
    Color color;
    switch (chartType.toString()) {
      case 'histogram':
        icon = Icons.insert_chart;
        color = Colors.blue;
        break;
      case 'bar':
        icon = Icons.bar_chart;
        color = Colors.green;
        break;
      case 'line':
        icon = Icons.show_chart;
        color = Colors.orange;
        break;
      default:
        icon = Icons.pie_chart;
        color = Colors.purple;
    }
    
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chartTitle.toString(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        chart['explanation']?.toString() ?? _getChartDescription(chartType.toString()),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Simple visualization
            _buildSimpleChart(chartType.toString(), data, color),
          ],
        ),
      ),
    );
  }

  Widget _buildActualChartCard(dynamic chart, String imageUrl, String? imageExplanation) {
    final chartType = chart['type'] ?? 'unknown';
    final chartTitle = chart['title'] ?? chart['column'] ?? 'Chart';
    final explanation = chart['explanation']?.toString() ?? '';
    
    // Get the base URL for API
    final baseUrl = AppConstants.baseUrl;
    final fullImageUrl = '$baseUrl$imageUrl';
    
    IconData icon;
    Color color;
    switch (chartType.toString()) {
      case 'histogram':
        icon = Icons.equalizer;
        color = Colors.blue;
        break;
      case 'bar':
        icon = Icons.bar_chart;
        color = Colors.green;
        break;
      case 'line':
        icon = Icons.show_chart;
        color = Colors.orange;
        break;
      default:
        icon = Icons.pie_chart;
        color = Colors.purple;
    }
    
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    chartTitle.toString(),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Actual chart image
          Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                fullImageUrl,
                height: 200,
                width: double.infinity,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    height: 200,
                    alignment: Alignment.center,
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null 
                          ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes! 
                          : null,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    height: 200,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.broken_image, color: Colors.grey[400], size: 48),
                        const SizedBox(height: 8),
                        Text('Could not load chart', style: TextStyle(color: Colors.grey[600])),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          
          // Graph Explanation
          if (imageExplanation != null && imageExplanation.isNotEmpty)
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.analytics, color: color, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Graph Explanation',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    imageExplanation,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
  
  String _getChartDescription(String chartType) {
    switch (chartType) {
      case 'histogram':
        return 'Shows the distribution of values across bins';
      case 'bar':
        return 'Displays frequency of categories';
      case 'line':
        return 'Shows trend over time or sequence';
      default:
        return 'Data visualization';
    }
  }
  
  Widget _buildSimpleChart(String chartType, Map<String, dynamic> data, Color color) {
    // Build a simple text-based chart representation
    final labels = (data['labels'] as List<dynamic>?)?.cast<String>() ?? [];
    final values = (data['values'] as List<dynamic>?)?.cast<num>() ?? [];
    
    if (values.isEmpty) {
      return const Text(
        'No chart data available',
        style: TextStyle(color: AppTheme.textSecondary),
      );
    }
    
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...List.generate(values.length > 10 ? 10 : values.length, (i) {
          final label = i < labels.length ? labels[i] : 'Item $i';
          final value = values[i];
          final barLength = maxValue > 0 ? (value / maxValue * 20).round() : 0;
          
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 80,
                  child: Text(
                    label.toString().length > 10 
                        ? '${label.toString().substring(0, 10)}...' 
                        : label.toString(),
                    style: const TextStyle(fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 16,
                    child: Stack(
                      children: [
                        Container(
                          width: barLength * 6.0,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  value.toStringAsFixed(0),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          );
        }),
        if (values.length > 10)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '+ ${values.length - 10} more items',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
      ],
    );
  }
  
  Widget _buildColumnsCard(List<String> numericCols, List<String> categoricalCols) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Numeric Columns
            if (numericCols.isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.numbers, color: Colors.blue.shade700, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Numeric Columns (${numericCols.length})',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: numericCols.map((col) => _buildColumnChip(col, Colors.blue)).toList(),
              ),
              const SizedBox(height: 16),
            ],
            // Categorical Columns
            if (categoricalCols.isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.category, color: Colors.green.shade700, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Categorical Columns (${categoricalCols.length})',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categoricalCols.map((col) => _buildColumnChip(col, Colors.green)).toList(),
              ),
            ],
            if (numericCols.isEmpty && categoricalCols.isEmpty)
              const Text(
                'No columns detected',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildColumnChip(String name, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        name,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
