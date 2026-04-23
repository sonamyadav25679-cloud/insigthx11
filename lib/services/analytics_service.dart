import 'dart:math';

class ChartResult {
  final bool isSuccess;
  final List<Map<String, dynamic>>? chartData;
  final String? title;
  final String? description;
  final Map<String, dynamic>? summary;
  final List<String>? insights;
  final String? error;

  ChartResult.success({
    required this.chartData,
    required this.title,
    required this.description,
    required this.summary,
    required this.insights,
  })  : isSuccess = true,
        error = null;

  ChartResult.error(this.error)
      : isSuccess = false,
        chartData = null,
        title = null,
        description = null,
        summary = null,
        insights = null;
}

class AnalyticsService {

  // ==========================================================
  // BAR CHART
  // ==========================================================
  static ChartResult generateBarChart({
    required List<Map<String, dynamic>> rows,
    required String column,
  }) {
    if (rows.isEmpty) {
      return ChartResult.error("Dataset is empty");
    }

    final Map<String, int> frequency = {};

    for (var row in rows) {
      final value = row[column]?.toString() ?? "Unknown";
      frequency[value] = (frequency[value] ?? 0) + 1;
    }

    final chartData = frequency.entries.map((e) {
      return {
        "label": e.key,
        "value": e.value.toDouble(),
      };
    }).toList();

    final sorted = frequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ChartResult.success(
      chartData: chartData,
      title: "$column Distribution",
      description:
          "This bar chart shows how frequently each category appears in $column.",
      summary: {
        "total_records": rows.length,
        "total_categories": frequency.length,
        "most_common": sorted.first.key,
      },
      insights: [
        "Most common category is ${sorted.first.key}",
        "There are ${frequency.length} unique categories",
        "Useful to understand dominant groups in dataset",
      ],
    );
  }

  // ==========================================================
  // HISTOGRAM
  // ==========================================================
  static ChartResult generateHistogram({
    required List<Map<String, dynamic>> rows,
    required String column,
  }) {
    final values = rows
        .map((e) => double.tryParse(e[column].toString()))
        .whereType<double>()
        .toList();

    if (values.isEmpty) {
      return ChartResult.error("No numeric data found");
    }

    values.sort();

    double min = values.first;
    double max = values.last;
    double mean = values.reduce((a, b) => a + b) / values.length;

    int bins = 10;
    double binSize = (max - min) / bins;

    Map<String, int> histogram = {};

    for (var value in values) {
      int binIndex = ((value - min) / binSize).floor();
      if (binIndex == bins) binIndex--;

      double start = min + binIndex * binSize;
      double end = start + binSize;

      String range =
          "${start.toStringAsFixed(1)}-${end.toStringAsFixed(1)}";

      histogram[range] = (histogram[range] ?? 0) + 1;
    }

    final chartData = histogram.entries.map((e) {
      return {
        "range": e.key,
        "count": e.value.toDouble(),
      };
    }).toList();

    return ChartResult.success(
      chartData: chartData,
      title: "$column Distribution",
      description:
          "Histogram showing distribution of numeric values in $column.",
      summary: {
        "min": min,
        "max": max,
        "mean": mean,
        "total_records": values.length,
      },
      insights: [
        "Minimum value is $min",
        "Maximum value is $max",
        "Average value is ${mean.toStringAsFixed(2)}",
        "Tallest bar represents most common range",
      ],
    );
  }

  // ==========================================================
  // LINE CHART
  // ==========================================================
  static ChartResult generateLineChart({
    required List<Map<String, dynamic>> rows,
    required String xColumn,
    required String yColumn,
  }) {
    final chartData = <Map<String, dynamic>>[];
    final values = <double>[];

    for (var row in rows) {
      final y = double.tryParse(row[yColumn].toString());
      final x = row[xColumn];

      if (y != null && x != null) {
        chartData.add({"x": x, "y": y});
        values.add(y);
      }
    }

    if (chartData.isEmpty) {
      return ChartResult.error("Cannot generate line chart");
    }

    double mean = values.reduce((a, b) => a + b) / values.length;

    return ChartResult.success(
      chartData: chartData,
      title: "$yColumn over $xColumn",
      description:
          "Line chart showing trend of $yColumn across $xColumn.",
      summary: {
        "average_value": mean,
        "data_points": chartData.length,
      },
      insights: [
        "Shows trend or progression",
        "Average value is ${mean.toStringAsFixed(2)}",
        "Upward slope indicates growth, downward indicates decline",
      ],
    );
  }

  // ==========================================================
  // SCATTER PLOT + CORRELATION
  // ==========================================================
  static ChartResult generateScatterPlot({
    required List<Map<String, dynamic>> rows,
    required String xColumn,
    required String yColumn,
  }) {
    final chartData = <Map<String, dynamic>>[];
    final xValues = <double>[];
    final yValues = <double>[];

    for (var row in rows) {
      final x = double.tryParse(row[xColumn].toString());
      final y = double.tryParse(row[yColumn].toString());

      if (x != null && y != null) {
        chartData.add({"x": x, "y": y});
        xValues.add(x);
        yValues.add(y);
      }
    }

    if (chartData.isEmpty) {
      return ChartResult.error("Not enough numeric data");
    }

    double correlation = _calculateCorrelation(xValues, yValues);

    String relation;
    if (correlation > 0.7) {
      relation = "Strong Positive Correlation";
    } else if (correlation < -0.7) {
      relation = "Strong Negative Correlation";
    } else {
      relation = "Weak or Moderate Correlation";
    }

    return ChartResult.success(
      chartData: chartData,
      title: "$xColumn vs $yColumn",
      description:
          "Scatter plot showing relationship between two numeric variables.",
      summary: {
        "correlation_coefficient": correlation,
        "data_points": chartData.length,
      },
      insights: [
        "Correlation coefficient: ${correlation.toStringAsFixed(2)}",
        relation,
        "Closer to 1 or -1 means stronger relationship",
      ],
    );
  }

  // ==========================================================
  // CORRELATION CALCULATION
  // ==========================================================
  static double _calculateCorrelation(
      List<double> x, List<double> y) {
    int n = x.length;
    
    // Handle edge case of empty or single-element lists
    if (n < 2) {
      return 0.0;
    }
    
    double meanX = x.reduce((a, b) => a + b) / n;
    double meanY = y.reduce((a, b) => a + b) / n;

    double numerator = 0;
    double denomX = 0;
    double denomY = 0;

    for (int i = 0; i < n; i++) {
      numerator += (x[i] - meanX) * (y[i] - meanY);
      denomX += (x[i] - meanX) * (x[i] - meanX);
      denomY += (y[i] - meanY) * (y[i] - meanY);
    }

    // Handle division by zero case (when all values are identical)
    double denominator = sqrt(denomX) * sqrt(denomY);
    if (denominator == 0) {
      return 0.0;
    }
    
    return numerator / denominator;
  }
}