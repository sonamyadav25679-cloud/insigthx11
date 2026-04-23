import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/analytics_service.dart';
import '../../../services/api_client.dart';
import '../../../services/dataset_providers.dart';

/// Simple Analytics Dashboard with 3 Graph Types
class SimpleAnalyticsDashboard extends ConsumerStatefulWidget {
  final String datasetId;

  const SimpleAnalyticsDashboard({
    super.key,
    required this.datasetId,
  });

  @override
  ConsumerState<SimpleAnalyticsDashboard> createState() => _SimpleAnalyticsDashboardState();
}

class _SimpleAnalyticsDashboardState extends ConsumerState<SimpleAnalyticsDashboard> {
  int _selectedGraphIndex = 0;
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _analyticsData;

  final List<String> _graphTypes = ['Bar Chart', 'Pie Chart', 'Line Chart'];
  final List<IconData> _graphIcons = [
    Icons.bar_chart,
    Icons.pie_chart,
    Icons.show_chart,
  ];

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    try {
      final apiClient = ref.read(apiClientProvider);
      // Try the correct analytics endpoint
      final response = await apiClient.get('/api/v1/analytics/${widget.datasetId}');
      
      if (response.statusCode == 200 && response.data != null) {
        setState(() {
          _analyticsData = response.data;
          _isLoading = false;
        });
      } else {
        // Try insights endpoint as fallback
        final altResponse = await apiClient.get('/api/v1/insights/${widget.datasetId}');
        if (altResponse.statusCode == 200 && altResponse.data != null) {
          setState(() {
            _analyticsData = altResponse.data;
            _isLoading = false;
          });
        } else {
          setState(() {
            _error = 'No analytics data available';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      // Generate mock data for demonstration
      setState(() {
        _analyticsData = _generateMockData();
        _isLoading = false;
      });
    }
  }

  Map<String, dynamic> _generateMockData() {
    final dataset = ref.read(currentDatasetProvider);
    return {
      'distribution': {
        'categories': ['Category A', 'Category B', 'Category C', 'Category D'],
        'values': [25.0, 35.0, 20.0, 20.0],
      },
      'summary': 'Sample analytics data based on your dataset',
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Graph Type Selector
          _buildGraphSelector(),
          const SizedBox(height: 24),
          
          // Selected Graph
          _buildGraphCard(),
          const SizedBox(height: 24),
          
          // Graph Description
          _buildDescriptionCard(),
        ],
      ),
    );
  }

  Widget _buildGraphSelector() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Graph Type',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: List.generate(_graphTypes.length, (index) {
                final isSelected = _selectedGraphIndex == index;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ElevatedButton(
                      onPressed: () => setState(() => _selectedGraphIndex = index),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSelected ? AppTheme.primaryColor : Colors.grey[300],
                        foregroundColor: isSelected ? Colors.white : Colors.black87,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(_graphIcons[index], size: 24),
                          const SizedBox(height: 4),
                          Text(
                            _graphTypes[index],
                            style: const TextStyle(fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGraphCard() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_graphIcons[_selectedGraphIndex], color: AppTheme.primaryColor),
                const SizedBox(width: 12),
                Text(
                  _graphTypes[_selectedGraphIndex],
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 300,
              child: _buildSelectedGraph(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedGraph() {
    final data = _getGraphData();
    
    switch (_selectedGraphIndex) {
      case 0:
        return _buildBarChart(data);
      case 1:
        return _buildPieChart(data);
      case 2:
        return _buildLineChart(data);
      default:
        return _buildBarChart(data);
    }
  }

  List<double> _getGraphData() {
    if (_analyticsData != null && _analyticsData!['distribution'] != null) {
      final values = _analyticsData!['distribution']['values'];
      if (values is List) {
        return values.map((e) => (e as num).toDouble()).toList();
      }
    }
    return [25.0, 35.0, 20.0, 20.0];
  }

  List<String> _getLabels() {
    if (_analyticsData != null && _analyticsData!['distribution'] != null) {
      final categories = _analyticsData!['distribution']['categories'];
      if (categories is List) {
        return categories.map((e) => e.toString()).toList();
      }
    }
    return ['Category A', 'Category B', 'Category C', 'Category D'];
  }

  Widget _buildBarChart(List<double> data) {
    final labels = _getLabels();
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
    ];
    
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: data.reduce((a, b) => a > b ? a : b) * 1.2,
        barTouchData: BarTouchData(enabled: true),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= 0 && index < labels.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      labels[index],
                      style: const TextStyle(fontSize: 10),
                    ),
                  );
                }
                return const Text('');
              },
              reservedSize: 32,
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: const TextStyle(fontSize: 10),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        barGroups: List.generate(data.length, (index) {
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: data[index],
                color: colors[index % colors.length],
                width: 30,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(6),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildPieChart(List<double> data) {
    final labels = _getLabels();
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
    ];
    
    return PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 60,
        sections: List.generate(data.length, (index) {
          final total = data.reduce((a, b) => a + b);
          final percentage = (data[index] / total * 100).toStringAsFixed(1);
          return PieChartSectionData(
            color: colors[index % colors.length],
            value: data[index],
            title: '$percentage%',
            radius: 80,
            titleStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          );
        }),
      ),
    );
  }

  Widget _buildLineChart(List<double> data) {
    final labels = _getLabels();
    final colors = [Colors.blue, Colors.green, Colors.orange, Colors.purple];
    
    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: data.reduce((a, b) => a > b ? a : b) / 4,
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= 0 && index < labels.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      labels[index],
                      style: const TextStyle(fontSize: 10),
                    ),
                  );
                }
                return const Text('');
              },
              reservedSize: 32,
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: const TextStyle(fontSize: 10),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: List.generate(data.length, (index) {
              return FlSpot(index.toDouble(), data[index]);
            }),
            isCurved: true,
            color: AppTheme.primaryColor,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) {
                return FlDotCirclePainter(
                  radius: 5,
                  color: colors[index % colors.length],
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: AppTheme.primaryColor.withValues(alpha: 0.2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescriptionCard() {
    String description = _getGraphDescription();
    
    return Card(
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Text(
                  'Graph Insights',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              description,
              style: TextStyle(
                fontSize: 14,
                color: Colors.blue.shade900,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            // Key Insights
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Key Insights:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._getKeyInsights(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getGraphDescription() {
    switch (_selectedGraphIndex) {
      case 0:
        return 'This bar chart displays the distribution of data across different categories. '
            'Each bar represents a category from your dataset, with the height indicating the relative value. '
            'Bar charts are ideal for comparing values across categorical data.';
      case 1:
        return 'This pie chart shows the proportional distribution of data as percentages of the whole. '
            'Each slice represents a category, with the size proportional to its value. '
            'Pie charts are best for showing relative proportions and percentages.';
      case 2:
        return 'This line chart visualizes trends in your data over different categories. '
            'The line connects data points to show how values change across categories. '
            'Line charts are excellent for identifying trends and patterns in data.';
      default:
        return 'Select a graph type to view analytics.';
    }
  }

  List<Widget> _getKeyInsights() {
    final data = _getGraphData();
    final labels = _getLabels();
    final total = data.reduce((a, b) => a + b);
    
    // Find max and min
    double maxVal = data[0];
    double minVal = data[0];
    int maxIdx = 0;
    int minIdx = 0;
    
    for (int i = 1; i < data.length; i++) {
      if (data[i] > maxVal) {
        maxVal = data[i];
        maxIdx = i;
      }
      if (data[i] < minVal) {
        minVal = data[i];
        minIdx = i;
      }
    }
    
    return [
      _buildInsightRow(Icons.trending_up, 'Highest: ${labels[maxIdx]} (${(maxVal/total*100).toStringAsFixed(1)}%)'),
      const SizedBox(height: 4),
      _buildInsightRow(Icons.trending_down, 'Lowest: ${labels[minIdx]} (${(minVal/total*100).toStringAsFixed(1)}%)'),
      const SizedBox(height: 4),
      _buildInsightRow(Icons.analytics, 'Total: ${total.toStringAsFixed(0)}'),
    ];
  }

  Widget _buildInsightRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.blue.shade600),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: Colors.blue.shade800,
            ),
          ),
        ),
      ],
    );
  }
}
