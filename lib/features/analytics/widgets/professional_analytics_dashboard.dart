import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:fl_chart/fl_chart.dart';

class AnalyticsData {
  final Map<String, dynamic> summary;
  final Map<String, dynamic> statistics;
  final List<dynamic> charts;

  AnalyticsData({required this.summary, required this.statistics, required this.charts});

  factory AnalyticsData.fromJson(Map<String, dynamic> json) {
    return AnalyticsData(
      summary: json['summary'] ?? {},
      statistics: json['statistics'] ?? {},
      charts: json['charts'] ?? [],
    );
  }
}

class ChartData {
  final String type;
  final String title;
  final List<dynamic> x;
  final List<dynamic> y;
  final String explanation;
  final String? imageUrl;
  final String? imageExplanation;

  ChartData({
    required this.type,
    required this.title,
    required this.x,
    required this.y,
    required this.explanation,
    this.imageUrl,
    this.imageExplanation,
  });

  factory ChartData.fromJson(Map<String, dynamic> json) {
    return ChartData(
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      x: json['x'] ?? [],
      y: json['y'] ?? [],
      explanation: json['explanation']?.toString() ?? '',
      imageUrl: json['image_url']?.toString(),
      imageExplanation: json['image_explanation']?.toString(),
    );
  }
}

class ProfessionalAnalyticsDashboard extends StatefulWidget {
  final String datasetId;
  final String baseUrl;

  const ProfessionalAnalyticsDashboard({
    super.key,
    required this.datasetId,
    this.baseUrl = 'http://10.0.2.2:8000',
  });

  @override
  State<ProfessionalAnalyticsDashboard> createState() =>
      _ProfessionalAnalyticsDashboardState();
}

class _ProfessionalAnalyticsDashboardState
    extends State<ProfessionalAnalyticsDashboard> {
  AnalyticsData? _analyticsData;
  bool _isLoading = true;
  String? _error;
  String _selectedChart = 'bar';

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
      final dio = Dio(BaseOptions(
        baseUrl: widget.baseUrl,
        connectTimeout: const Duration(seconds: 30),
      ));
      final response = await dio.get('/api/v1/analytics/${widget.datasetId}');
      if (response.statusCode == 200) {
        setState(() {
          _analyticsData = AnalyticsData.fromJson(response.data);
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Error loading data'),
            ElevatedButton(
              onPressed: _loadAnalytics,
              child: const Text('Retry'),
            )
          ],
        ),
      );
    }

    final summary = _analyticsData?.summary ?? {};
    final stats = _analyticsData?.statistics ?? {};
    final allCharts = _analyticsData?.charts ?? [];
    final chartList = allCharts
        .map((c) => ChartData.fromJson(c as Map<String, dynamic>))
        .toList();

    ChartData? barChart =
        chartList.where((c) => c.type == 'bar').firstOrNull;
    ChartData? histogramChart =
        chartList.where((c) => c.type == 'histogram').firstOrNull;
    ChartData? lineChart =
        chartList.where((c) => c.type == 'line').firstOrNull;

    final chartsMap = <String, ChartData>{};
    if (barChart != null) chartsMap['bar'] = barChart;
    if (histogramChart != null) chartsMap['histogram'] = histogramChart;
    if (lineChart != null) chartsMap['line'] = lineChart;

    final rows = summary['rows'] ?? 0;
    final columns = summary['columns'] ?? 0;
    final numericCols =
        (summary['numeric_columns'] as List?)?.length ?? 0;
    final categoricalCols =
        (summary['categorical_columns'] as List?)?.length ?? 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Clean Dashboard Header
          _buildCleanHeader(rows, columns, numericCols, categoricalCols),
          const SizedBox(height: 20),

          // Chart Selector
          if (chartsMap.isNotEmpty) ...[
            _buildCleanChartSelector(chartsMap),
            const SizedBox(height: 16),

            // Main Chart Display
            if (chartsMap[_selectedChart] != null)
              _buildCleanChartSection(chartsMap[_selectedChart]!),
          ],

          // Statistics Summary
          if (stats.isNotEmpty) _buildCleanStatsSection(stats),
        ],
      ),
    );
  }

  Widget _buildCleanHeader(
      int rows, int columns, int numericCols, int categoricalCols) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.analytics, color: Colors.white, size: 28),
              SizedBox(width: 12),
              Text('Analytics Dashboard',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildCleanStatItem('Rows', '$rows'),
              _buildCleanStatItem('Columns', '$columns'),
              _buildCleanStatItem('Numeric', '$numericCols'),
              _buildCleanStatItem('Categories', '$categoricalCols'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCleanStatItem(String label, String value) {
    return Column(
      children: [
        Text(value,
            style:
                const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
      ],
    );
  }

  Widget _buildCleanChartSelector(Map<String, ChartData> chartsMap) {
    final options = chartsMap.keys.toList();
    if (options.isEmpty) return const SizedBox.shrink();

    if (!options.contains(_selectedChart)) {
      _selectedChart = options.first;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.bar_chart, color: Color(0xFF6366F1), size: 20),
          const SizedBox(width: 12),
          const Text('View:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButton<String>(
              value: _selectedChart,
              isExpanded: true,
              underline: const SizedBox(),
              items: options
                  .map((type) => DropdownMenuItem(
                        value: type,
                        child: Text(_getChartTypeName(type),
                            style: const TextStyle(fontSize: 14)),
                      ))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedChart = val);
              },
            ),
          ),
        ],
      ),
    );
  }

  String _getChartTypeName(String type) {
    switch (type) {
      case 'bar':
        return 'Bar Chart';
      case 'pie':
        return 'Pie Chart';
      case 'histogram':
        return 'Histogram';
      case 'line':
        return 'Line Chart';
      default:
        return type;
    }
  }

  Widget _buildCleanChartSection(ChartData chart) {
    // If we have an actual chart image, display it
    if (chart.imageUrl != null && chart.imageUrl!.isNotEmpty) {
      return _buildActualChartImage(chart);
    }

    // Otherwise, use FL Chart
    if (chart.x.isEmpty || chart.y.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: const Center(child: Text('No data available')),
      );
    }

    Color color = chart.type == 'pie'
        ? const Color(0xFFF59E0B)
        : (chart.type == 'bar'
            ? const Color(0xFF6366F1)
            : (chart.type == 'line'
                ? const Color(0xFF10B981)
                : const Color(0xFF8B5CF6)));

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 15)
        ],
      ),
      child: Column(
        children: [
          // Chart Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius:
                  const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Icon(_getChartIcon(chart.type), color: color, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(chart.title,
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),

          // Chart
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(height: 280, child: _buildFlChart(chart, color)),
          ),
        ],
      ),
    );
  }

  Widget _buildActualChartImage(ChartData chart) {
    final imageUrl = '${widget.baseUrl}${chart.imageUrl}';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 15)
        ],
      ),
      child: Column(
        children: [
          // Chart Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF6366F1).withValues(alpha: 0.1),
              borderRadius:
                  const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Icon(_getChartIcon(chart.type),
                    color: const Color(0xFF6366F1), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(chart.title,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6366F1)),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),

          // Actual Chart Image
          Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                imageUrl,
                height: 280,
                width: double.infinity,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    height: 280,
                    alignment: Alignment.center,
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                              loadingProgress.expectedTotalBytes!
                          : null,
                      color: const Color(0xFF6366F1),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    height: 280,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.broken_image,
                            color: Colors.grey[400], size: 48),
                        const SizedBox(height: 8),
                        Text('Could not load chart',
                            style: TextStyle(color: Colors.grey[600])),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),

          // Graph Explanation
          if (chart.imageExplanation != null &&
              chart.imageExplanation!.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.lightbulb_outline,
                          color: Color(0xFF6366F1), size: 18),
                      SizedBox(width: 8),
                      Text('Graph Explanation',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF6366F1))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    chart.imageExplanation!,
                    style: const TextStyle(
                        fontSize: 13, color: Color(0xFF475569), height: 1.5),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  IconData _getChartIcon(String type) {
    switch (type) {
      case 'bar':
        return Icons.bar_chart;
      case 'line':
        return Icons.show_chart;
      case 'histogram':
        return Icons.equalizer;
      case 'pie':
        return Icons.pie_chart;
      default:
        return Icons.analytics;
    }
  }

  Widget _buildFlChart(ChartData chart, Color color) {
    if (chart.type == 'pie') return _buildPieChart(chart);
    if (chart.type == 'line') return _buildLineChart(chart, color);
    if (chart.type == 'histogram') return _buildBarChart(chart, color);
    return _buildBarChart(chart, color);
  }

  Widget _buildPieChart(ChartData chart) {
    final values = chart.y.map((e) => (e as num).toDouble()).toList();
    final total = values.fold(0.0, (a, b) => a + b);
    if (total == 0) return const Center(child: Text('No data'));

    final colors = const [
      Color(0xFF6366F1),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFF8B5CF6),
      Color(0xFFEF4444),
      Color(0xFF06B6D4),
      Color(0xFFEC4899),
      Color(0xFFF97316),
    ];

    return PieChart(PieChartData(
      sectionsSpace: 2,
      centerSpaceRadius: 60,
      sections: List.generate(values.length, (i) {
        final pct = (values[i] / total * 100).toStringAsFixed(0);
        return PieChartSectionData(
          color: colors[i % colors.length],
          value: values[i],
          title: '$pct%',
          radius: 80,
          titleStyle: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
        );
      }),
    ));
  }

  Widget _buildLineChart(ChartData chart, Color color) {
    final spots = List.generate(
        chart.y.length, (i) => FlSpot(i.toDouble(), (chart.y[i] as num).toDouble()));
    return LineChart(LineChartData(
      gridData: FlGridData(
          show: true, drawVerticalLine: true, horizontalInterval: 20, verticalInterval: 1),
      titlesData: FlTitlesData(
        leftTitles: AxisTitles(
            sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (val, meta) =>
                    Text(_fmt(val), style: const TextStyle(fontSize: 10)))),
        bottomTitles: AxisTitles(
            sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                getTitlesWidget: (val, meta) {
                  final idx = val.toInt();
                  if (idx >= 0 && idx < chart.x.length && idx % 2 == 0) {
                    final label = chart.x[idx].toString();
                    return Text(label.length > 6 ? label.substring(0, 5) : label,
                        style: const TextStyle(fontSize: 9));
                  }
                  return const Text('');
                })),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      borderData: FlBorderData(show: true),
      lineBarsData: [
        LineChartBarData(
            spots: spots,
            isCurved: true,
            color: color,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
                show: true, color: color.withValues(alpha: 0.2)))
      ],
    ));
  }

  Widget _buildBarChart(ChartData chart, Color color) {
    final barGroups = List.generate(
        chart.y.length,
        (i) => BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                  toY: (chart.y[i] as num).toDouble(),
                  color: color,
                  width: 20,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)))
            ]));
    return BarChart(BarChartData(
      gridData: FlGridData(show: true),
      titlesData: FlTitlesData(
        leftTitles: AxisTitles(
            sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (val, meta) =>
                    Text(_fmt(val), style: const TextStyle(fontSize: 10)))),
        bottomTitles: AxisTitles(
            sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                getTitlesWidget: (val, meta) {
                  final idx = val.toInt();
                  if (idx >= 0 && idx < chart.x.length && idx % 2 == 0) {
                    final label = chart.x[idx].toString();
                    return Text(label.length > 8 ? label.substring(0, 6) : label,
                        style: const TextStyle(fontSize: 9));
                  }
                  return const Text('');
                })),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      borderData: FlBorderData(show: false),
      barGroups: barGroups,
    ));
  }

  Widget _buildCleanStatsSection(Map<String, dynamic> stats) {
    final cols = stats.keys.toList();
    if (cols.isEmpty) return const SizedBox.shrink();

    // Only show first 3 columns for simplicity
    final displayCols = cols.take(3).toList();

    return Container(
      margin: const EdgeInsets.only(top: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 15)
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.1),
              borderRadius:
                  const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
            ),
            child: const Row(
              children: [
                Icon(Icons.table_chart, color: Color(0xFF10B981), size: 20),
                SizedBox(width: 10),
                Text('Statistical Summary',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF10B981))),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Table(
              columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1)},
              children: [
                TableRow(
                  decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: Colors.grey.shade200))),
                  children: [
                    _buildTableHeader('Column'),
                    _buildTableHeader('Mean'),
                  ],
                ),
                ...displayCols.map((c) {
                  final s = stats[c] as Map<String, dynamic>;
                  return TableRow(
                    children: [
                      _buildTableCell(c, isHeader: true),
                      _buildTableCell(_v(s['mean'])),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(String text) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Text(text,
          style:
              const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF64748B))),
    );
  }

  Widget _buildTableCell(String text, {bool isHeader = false}) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Text(text,
          style: TextStyle(
              fontSize: 13,
              color: isHeader ? const Color(0xFF6366F1) : const Color(0xFF475569))),
    );
  }

  String _fmt(double v) =>
      v.abs() >= 1000 ? '${(v / 1000).toStringAsFixed(1)}K' : v.toStringAsFixed(0);

  String _v(dynamic v) {
    if (v == null) return '-';
    if (v is double || v is int) {
      if ((v as double).isNaN || (v as double).isInfinite) return '-';
      return v.toStringAsFixed(2);
    }
    return v.toString();
  }
}
