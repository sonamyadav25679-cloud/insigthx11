import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:data_table_2/data_table_2.dart';
import '../../../services/api_client.dart';
import '../../../services/dataset_providers.dart';
import '../../../core/theme/app_theme.dart';

/// Professional Analytics Dashboard with 4 chart types and dropdown selector
class CleanAnalyticsDashboard extends ConsumerStatefulWidget {
  final String datasetId;
  
  const CleanAnalyticsDashboard({
    super.key,
    required this.datasetId,
  });

  @override
  ConsumerState<CleanAnalyticsDashboard> createState() => _CleanAnalyticsDashboardState();
}

class _CleanAnalyticsDashboardState extends ConsumerState<CleanAnalyticsDashboard> {
  String _selectedChartType = 'Bar Chart';
  Map<String, dynamic>? _analyticsData;
  bool _isLoading = true;
  String? _error;
  
  final List<String> _chartTypes = ['Bar Chart', 'Pie Chart', 'Histogram', 'Line Chart'];

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    try {
      final apiClient = ApiClient();
      final analyticsApi = AnalyticsApi(apiClient);
      final data = await analyticsApi.getStatistics(widget.datasetId);
      
      setState(() {
        _analyticsData = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dataset = ref.watch(currentDatasetProvider);
    
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }
    
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text('Error: $_error'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadAnalytics,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Section
          _buildHeader(dataset?.name ?? 'Unknown Dataset'),
          const SizedBox(height: 24),
          
          // Chart Type Selector
          _buildChartTypeSelector(),
          const SizedBox(height: 24),
          
          // Chart Display
          _buildChartDisplay(),
          const SizedBox(height: 24),
          
          // Explanation Section
          _buildExplanationSection(),
          const SizedBox(height: 32),
          
          // Data Table Preview
          _buildDataTablePreview(),
        ],
      ),
    );
  }

  Widget _buildHeader(String datasetName) {
    final summary = _analyticsData?['summary'] ?? {};
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.analytics, color: Colors.white, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Analytics Dashboard',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Dataset: $datasetName',
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildStatChip('Rows', '${summary['rows'] ?? 0}'),
              _buildStatChip('Columns', '${summary['columns'] ?? 0}'),
              _buildStatChip('Numeric', '${(summary['numeric_columns'] as List?)?.length ?? 0}'),
              _buildStatChip('Categorical', '${(summary['categorical_columns'] as List?)?.length ?? 0}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(width: 4),
          Text(value, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildChartTypeSelector() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bar_chart, color: AppTheme.primaryColor),
                    const SizedBox(width: 8),
                    Text(
                      'Chart Type:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.primaryColor),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedChartType,
                      isExpanded: true,
                      icon: Icon(Icons.arrow_drop_down, color: AppTheme.primaryColor),
                      items: _chartTypes.map((type) {
                        return DropdownMenuItem(
                          value: type,
                          child: Text(type, style: const TextStyle(fontSize: 14)),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _selectedChartType = value;
                          });
                        }
                      },
                    ),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Icon(Icons.bar_chart, color: AppTheme.primaryColor),
                const SizedBox(width: 12),
                Text(
                  'Select Chart Type:',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.primaryColor),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedChartType,
                        isExpanded: true,
                        icon: Icon(Icons.arrow_drop_down, color: AppTheme.primaryColor),
                        items: _chartTypes.map((type) {
                          return DropdownMenuItem(
                            value: type,
                            child: Text(type),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _selectedChartType = value;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildChartDisplay() {
    final charts = _analyticsData?['charts'] as List? ?? [];
    
    // Get data for the selected chart type
    List<dynamic> chartData = [];
    String chartTitle = '';
    
    switch (_selectedChartType) {
      case 'Bar Chart':
        final barCharts = charts.where((c) => c['type'] == 'bar').toList();
        if (barCharts.isNotEmpty) {
          chartData = barCharts.first['y'] ?? [];
          chartTitle = barCharts.first['title'] ?? 'Bar Chart';
        }
        break;
      case 'Pie Chart':
        final barCharts = charts.where((c) => c['type'] == 'bar').toList();
        if (barCharts.isNotEmpty) {
          chartData = barCharts.first['y'] ?? [];
          chartTitle = '${barCharts.first['title'] ?? 'Category'} Distribution';
        }
        break;
      case 'Histogram':
        final histCharts = charts.where((c) => c['type'] == 'histogram').toList();
        if (histCharts.isNotEmpty) {
          chartData = histCharts.first['y'] ?? [];
          chartTitle = histCharts.first['title'] ?? 'Histogram';
        }
        break;
      case 'Line Chart':
        final lineCharts = charts.where((c) => c['type'] == 'line').toList();
        if (lineCharts.isNotEmpty) {
          chartData = lineCharts.first['y'] ?? [];
          chartTitle = lineCharts.first['title'] ?? 'Line Chart';
        }
        break;
    }

    if (chartData.isEmpty) {
      final screenHeight = MediaQuery.of(context).size.height;
      return Container(
        height: screenHeight * 0.4,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bar_chart, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No data available for this chart type',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    final screenHeight = MediaQuery.of(context).size.height;
    final chartHeight = screenHeight * 0.45;
    
    return Container(
      height: chartHeight,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            chartTitle,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _buildSelectedChart(chartData),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedChart(List<dynamic> data) {
    final List<double> values = data.map((e) => (e is num) ? e.toDouble() : 0.0).cast<double>().toList();
    
    switch (_selectedChartType) {
      case 'Bar Chart':
        return _buildBarChart(values);
      case 'Pie Chart':
        return _buildPieChart(values);
      case 'Histogram':
        return _buildHistogramChart(values);
      case 'Line Chart':
        return _buildLineChart(values);
      default:
        return _buildBarChart(values);
    }
  }

  Widget _buildBarChart(List<double> values) {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: values.reduce((a, b) => a > b ? a : b) * 1.2,
        barTouchData: BarTouchData(enabled: true),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${value.toInt() + 1}',
                    style: TextStyle(color: Colors.grey[600], fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: TextStyle(color: Colors.grey[600], fontSize: 10),
                );
              },
            ),
          ),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        barGroups: values.asMap().entries.map((entry) {
          return BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                toY: entry.value,
                color: AppTheme.primaryColor,
                width: 30,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(6),
                ),
              ),
            ],
          );
        }).toList(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: values.reduce((a, b) => a > b ? a : b) / 4,
        ),
      ),
    );
  }

  Widget _buildPieChart(List<double> values) {
    final colors = [
      Colors.blue,
      Colors.orange,
      Colors.green,
      Colors.purple,
      Colors.red,
      Colors.teal,
      Colors.pink,
      Colors.amber,
    ];
    
    return PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 60,
        sections: values.asMap().entries.map((entry) {
          final total = values.reduce((a, b) => a + b);
          final percentage = total > 0 ? (entry.value / total * 100) : 0;
          return PieChartSectionData(
            color: colors[entry.key % colors.length],
            value: entry.value,
            title: '${percentage.toStringAsFixed(1)}%',
            radius: 80,
            titleStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildHistogramChart(List<double> values) {
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: values.reduce((a, b) => a > b ? a : b) * 1.2,
        barTouchData: BarTouchData(enabled: true),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${value.toInt() + 1}',
                    style: TextStyle(color: Colors.grey[600], fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: TextStyle(color: Colors.grey[600], fontSize: 10),
                );
              },
            ),
          ),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        barGroups: values.asMap().entries.map((entry) {
          return BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                toY: entry.value,
                color: Colors.orange,
                width: 25,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(4),
                ),
              ),
            ],
          );
        }).toList(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
        ),
      ),
    );
  }

  Widget _buildLineChart(List<double> values) {
    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: values.reduce((a, b) => a > b ? a : b) / 4,
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                if (value.toInt() % 5 != 0) return const SizedBox();
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${value.toInt() + 1}',
                    style: TextStyle(color: Colors.grey[600], fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: TextStyle(color: Colors.grey[600], fontSize: 10),
                );
              },
            ),
          ),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: values.asMap().entries.map((entry) {
              return FlSpot(entry.key.toDouble(), entry.value);
            }).toList(),
            isCurved: true,
            color: Colors.green,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: Colors.green,
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: Colors.green.withValues(alpha: 0.2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplanationSection() {
    String explanation = '';
    String chartType = _selectedChartType;
    
    switch (chartType) {
      case 'Bar Chart':
        explanation = _getBarChartExplanation();
        break;
      case 'Pie Chart':
        explanation = _getPieChartExplanation();
        break;
      case 'Histogram':
        explanation = _getHistogramExplanation();
        break;
      case 'Line Chart':
        explanation = _getLineChartExplanation();
        break;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.analytics, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Text(
                'Chart Explanation',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            explanation,
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textPrimary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  String _getBarChartExplanation() {
    final charts = _analyticsData?['charts'] as List? ?? [];
    final barCharts = charts.where((c) => c['type'] == 'bar').toList();
    
    // Use the actual explanation from backend if available
    if (barCharts.isNotEmpty) {
      final backendExplanation = barCharts.first['explanation'];
      if (backendExplanation != null && backendExplanation.toString().isNotEmpty) {
        return '''📊 Bar Chart Analysis

$backendExplanation

Key Insights:
• This chart shows categorical distribution of the data
• Compare values across different categories visually
• Identify dominant categories at a glance''';
      }
      
      // Fallback to data-based explanation
      final firstBar = barCharts.first;
      final xLabel = firstBar['x_label'] ?? 'Categories';
      final yLabel = firstBar['y_label'] ?? 'Count/Values';
      final title = firstBar['title'] ?? 'Bar Chart';
      final yValues = firstBar['y'] as List? ?? [];
      
      if (yValues.isNotEmpty) {
        final maxVal = yValues.map((v) => (v is num) ? v.toDouble() : 0.0).reduce((a, b) => a > b ? a : b);
        final total = yValues.map((v) => (v is num) ? v.toDouble() : 0.0).reduce((a, b) => a + b);
        final avg = total / yValues.length;
        
        return '''📊 $title

This bar chart shows the distribution of values across categories.

• The X-axis represents: $xLabel
• The Y-axis represents: $yLabel
• Maximum value: ${maxVal.toStringAsFixed(2)}
• Average value: ${avg.toStringAsFixed(2)}
• Total categories: ${yValues.length}

Key Insights:
• The highest bar indicates the category with maximum value
• Compare values visually across different categories
• This helps identify patterns and trends in categorical data''';
      }
      
      return '''📊 Bar Chart Analysis

• The X-axis represents: $xLabel
• The Y-axis represents: $yLabel

Key Insights:
• Higher bars indicate higher values in that category
• This helps users quickly understand which category performs the best''';
    }
    
    return '''📊 Bar Chart

This bar chart compares different categories in the dataset.

Key Insights:
• Higher bars indicate higher values in that category
• This helps users quickly understand which category performs the best''';
  }

  String _getPieChartExplanation() {
    final charts = _analyticsData?['charts'] as List? ?? [];
    // For pie chart, we use bar chart data but display as pie
    final barCharts = charts.where((c) => c['type'] == 'bar').toList();
    
    // Use the actual explanation from backend if available
    if (barCharts.isNotEmpty) {
      final backendExplanation = barCharts.first['explanation'];
      if (backendExplanation != null && backendExplanation.toString().isNotEmpty) {
        return '''🥧 Pie Chart Analysis

$backendExplanation

Key Insights:
• Each slice represents a category's share of the total
• Larger slices indicate more dominant categories
• Use this to understand proportional distribution''';
      }
      
      // Fallback to data-based explanation
      final values = barCharts.first['y'] as List? ?? [];
      final total = values.fold<double>(0, (sum, v) => sum + ((v is num) ? v.toDouble() : 0));
      
      if (values.isNotEmpty && total > 0) {
        // Calculate percentages for each slice
        final percentages = values.map((v) {
          final val = (v is num) ? v.toDouble() : 0.0;
          return (val / total * 100);
        }).toList();
        
        final maxPct = percentages.reduce((a, b) => a > b ? a : b);
        final minPct = percentages.reduce((a, b) => a < b ? a : b);
        
        return '''🥧 Pie Chart Distribution

This pie chart shows the percentage distribution of categories.

• Total dataset size: ${total.toInt()} items
• Number of categories: ${values.length}
• Largest slice: ${maxPct.toStringAsFixed(1)}%
• Smallest slice: ${minPct.toStringAsFixed(1)}%

Key Insights:
• Each slice represents a category's share of the total
• Larger slices indicate categories that contribute more
• This visualization helps identify dominant categories''';
      }
    }
    
    return '''🥧 Pie Chart

The pie chart shows the percentage distribution of different categories.

• Each slice represents a category's share of the total
• Larger slices indicate categories that contribute more to the dataset

Key Insights:
• This visualization helps identify the most dominant categories''';
  }

  String _getHistogramExplanation() {
    final charts = _analyticsData?['charts'] as List? ?? [];
    final histCharts = charts.where((c) => c['type'] == 'histogram').toList();
    
    // Use the actual explanation from backend if available
    if (histCharts.isNotEmpty) {
      final backendExplanation = histCharts.first['explanation'];
      if (backendExplanation != null && backendExplanation.toString().isNotEmpty) {
        return '''📈 Histogram Analysis

$backendExplanation

Key Insights:
• This shows the frequency distribution of numeric values
• Identify where most values are concentrated
• Understand the spread and shape of your data''';
      }
      
      // Fallback to data-based explanation
      final firstHist = histCharts.first;
      final columnName = firstHist['y_label'] ?? 'numeric data';
      final yValues = firstHist['y'] as List? ?? [];
      
      if (yValues.isNotEmpty) {
        final total = yValues.map((v) => (v is num) ? v.toDouble() : 0.0).reduce((a, b) => a + b);
        final maxFreq = yValues.map((v) => (v is num) ? v.toDouble() : 0.0).reduce((a, b) => a > b ? a : b);
        final avgFreq = total / yValues.length;
        
        return '''📊 Histogram Distribution

This histogram shows the frequency distribution of numeric data.

• Column analyzed: $columnName
• Number of bins: ${yValues.length}
• Maximum frequency: ${maxFreq.toInt()}
• Average frequency: ${avgFreq.toStringAsFixed(1)}

Key Insights:
• Shows where most values are concentrated (distribution center)
• Reveals the spread and variability of the data
• Identify patterns such as skewness in the data''';
      }
      
      return '''📊 Histogram

• Column analyzed: $columnName
• Shows frequency distribution of numeric values

Key Insights:
• This helps identify patterns such as skewness in the data
• Shows where most values are concentrated (center of distribution)''';
    }
    
    return '''📊 Histogram

The histogram shows the frequency distribution of numeric data in the dataset.

Key Insights:
• This helps identify patterns such as skewness in the data
• Shows where most values are concentrated (center of distribution)''';
  }

  String _getLineChartExplanation() {
    final charts = _analyticsData?['charts'] as List? ?? [];
    final lineCharts = charts.where((c) => c['type'] == 'line').toList();
    
    // Use the actual explanation from backend if available
    if (lineCharts.isNotEmpty) {
      final backendExplanation = lineCharts.first['explanation'];
      if (backendExplanation != null && backendExplanation.toString().isNotEmpty) {
        return '''📈 Line Chart Analysis

$backendExplanation

Key Insights:
• Shows trends and patterns over sequence or time
• Identify upward or downward trends
• Useful for forecasting future values''';
      }
      
      // Fallback to data-based explanation
      final firstLine = lineCharts.first;
      final yLabel = firstLine['y_label'] ?? 'Values';
      final yValues = firstLine['y'] as List? ?? [];
      
      if (yValues.length >= 2) {
        final first = (yValues.first is num) ? (yValues.first as num).toDouble() : 0.0;
        final last = (yValues.last is num) ? (yValues.last as num).toDouble() : 0.0;
        final maxVal = yValues.map((v) => (v is num) ? v.toDouble() : 0.0).reduce((a, b) => a > b ? a : b);
        final minVal = yValues.map((v) => (v is num) ? v.toDouble() : 0.0).reduce((a, b) => a < b ? a : b);
        final avg = yValues.map((v) => (v is num) ? v.toDouble() : 0.0).reduce((a, b) => a + b) / yValues.length;
        
        String trend = 'stable';
        if (last > first) trend = '📈 increasing (upward)';
        else if (last < first) trend = '📉 decreasing (downward)';
        
        return '''📊 Line Chart Trend Analysis

This line chart displays trends over ordered data points.

• Column analyzed: $yLabel
• Number of data points: ${yValues.length}
• Starting value: ${first.toStringAsFixed(2)}
• Ending value: ${last.toStringAsFixed(2)}
• Maximum value: ${maxVal.toStringAsFixed(2)}
• Minimum value: ${minVal.toStringAsFixed(2)}
• Average value: ${avg.toStringAsFixed(2)}
• Overall trend: $trend

Key Insights:
• The overall trend is $trend
• This visualization is ideal for identifying patterns over time
• Shows how values change and fluctuate across the dataset''';
      }
      
      return '''📊 Line Chart

• Column analyzed: $yLabel
• Shows trends over sequence or time

Key Insights:
• This visualization is ideal for identifying patterns over time''';
    }
    
    return '''📊 Line Chart

The line chart displays trends over time or ordered data points.

Key Insights:
• This visualization is ideal for identifying patterns over time
• Shows how values change and fluctuate across the dataset''';
  }

  Widget _buildDataTablePreview() {
    final dataset = ref.watch(currentDatasetProvider);
    final data = dataset?.data as List<dynamic>? ?? [];
    
    if (data.isEmpty) {
      return const SizedBox();
    }
    
    final columns = data.isNotEmpty 
        ? (data.first.keys.toList() as List<dynamic>).cast<String>() 
        : <String>[];
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.table_chart, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Text(
                'Data Preview',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              const Spacer(),
              Text(
                '${data.length} rows',
                style: TextStyle(color: Colors.grey[600]),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.35,
            child: DataTable2(
              columnSpacing: 12,
              horizontalMargin: 12,
              minWidth: 600,
              headingRowColor: WidgetStateProperty.all(AppTheme.primaryColor.withValues(alpha: 0.1)),
              columns: columns.map<DataColumn2>((col) {
                return DataColumn2(
                  label: Text(
                    col.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                );
              }).toList(),
              rows: data.take(10).map<DataRow2>((row) {
                return DataRow2(
                  cells: columns.map((col) {
                    final value = row[col];
                    return DataCell(
                      Text(
                        value?.toString() ?? '',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
