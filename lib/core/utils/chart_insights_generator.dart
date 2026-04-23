import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Generates comprehensive insights and explanations for charts
class ChartInsightsGenerator {
  
  /// Generate detailed insights for a specific chart type and data
  static Map<String, dynamic> generateChartInsights({
    required String chartType,
    required List<dynamic> data,
    required Map<String, dynamic> columnStats,
  }) {
    switch (chartType) {
      case 'bar_chart':
        return _generateBarChartInsights(data, columnStats);
      case 'line_chart':
        return _generateLineChartInsights(data, columnStats);
      case 'pie_chart':
        return _generatePieChartInsights(data, columnStats);
      case 'scatter_plot':
        return _generateScatterPlotInsights(data, columnStats);
      case 'histogram':
        return _generateHistogramInsights(data, columnStats);
      case 'area_chart':
        return _generateAreaChartInsights(data, columnStats);
      case 'box_plot':
        return _generateBoxPlotInsights(data, columnStats);
      default:
        return _generateDefaultInsights(data);
    }
  }

  static Map<String, dynamic> _generateBarChartInsights(
    List<dynamic> data, 
    Map<String, dynamic> columnStats,
  ) {
    if (data.isEmpty) {
      return _emptyInsights();
    }

    // Find highest and lowest bars
    double maxValue = double.negativeInfinity;
    double minValue = double.infinity;
    String maxLabel = '';
    String minLabel = '';
    
    for (final item in data) {
      final value = (item['value'] as num?)?.toDouble() ?? 0;
      final label = item['label']?.toString() ?? '';
      
      if (value > maxValue) {
        maxValue = value;
        maxLabel = label;
      }
      if (value < minValue) {
        minValue = value;
        minLabel = label;
      }
    }

    // Calculate average
    double sum = 0;
    for (final item in data) {
      sum += (item['value'] as num?)?.toDouble() ?? 0;
    }
    final avg = sum / data.length;

    return {
      'title': 'Bar Chart Analysis',
      'description': 'This bar chart compares values across different categories. '
          'Each bar represents a category with its height proportional to the value.',
      'highest': {'label': maxLabel, 'value': maxValue},
      'lowest': {'label': minLabel, 'value': minValue},
      'average': avg,
      'total': sum,
      'insights': _generateBarInsights(maxValue, minValue, avg, data.length, maxLabel, minLabel),
      'businessInsight': _generateBarBusinessInsight(maxValue, minValue, maxLabel, minLabel),
    };
  }

  static List<String> _generateBarInsights(
    double max, 
    double min, 
    double avg, 
    int count,
    String maxLabel,
    String minLabel,
  ) {
    final insights = <String>[];
    
    // Range insight
    final range = max - min;
    insights.add('The values range from ${min.toStringAsFixed(1)} to ${max.toStringAsFixed(1)}, '
        'spanning a range of ${range.toStringAsFixed(1)} units.');
    
    // Distribution insight
    if (max > avg * 2) {
      insights.add('$maxLabel stands out with a value significantly above average '
          '(${((max / avg - 1) * 100).toStringAsFixed(0)}% higher).');
    }
    
    // Comparison insight
    if (min > 0) {
      final ratio = max / min;
      if (ratio > 5) {
        insights.add('There\'s a significant disparity - $maxLabel is ${ratio.toStringAsFixed(1)}x '
            'larger than $minLabel.');
      }
    }
    
    // Average insight
    insights.add('The average value across categories is ${avg.toStringAsFixed(1)}.');
    
    return insights;
  }

  static String _generateBarBusinessInsight(
    double max, 
    double min, 
    String maxLabel,
    String minLabel,
  ) {
    return 'Focus on $maxLabel which shows the highest performance. '
        'Consider investigating $minLabel to understand why it\'s underperforming '
        'and apply best practices from the top performer.';
  }

  static Map<String, dynamic> _generateLineChartInsights(
    List<dynamic> data, 
    Map<String, dynamic> columnStats,
  ) {
    if (data.isEmpty) return _emptyInsights();

    // Analyze trend
    double firstValue = 0;
    double lastValue = 0;
    bool isFirst = true;
    
    for (final item in data) {
      if (item is Map && item.containsKey('data')) {
        final lineData = item['data'] as List?;
        if (lineData != null && lineData.isNotEmpty) {
          if (isFirst) {
            firstValue = (lineData.first as num).toDouble();
            isFirst = false;
          }
          lastValue = (lineData.last as num).toDouble();
        }
      }
    }

    final trend = lastValue > firstValue ? 'upward' : (lastValue < firstValue ? 'downward' : 'stable');
    final changePercent = firstValue != 0 ? ((lastValue - firstValue) / firstValue * 100) : 0.0;

    return {
      'title': 'Line Chart Analysis',
      'description': 'This line chart shows how values change over time or sequence. '
          'The trend reveals the overall direction of the data.',
      'trend': trend,
      'change': changePercent,
      'startValue': firstValue,
      'endValue': lastValue,
      'insights': _generateLineInsights(trend, changePercent, firstValue, lastValue),
      'businessInsight': _generateLineBusinessInsight(trend, changePercent),
    };
  }

  static List<String> _generateLineInsights(
    String trend, 
    double change,
    double start,
    double end,
  ) {
    final insights = <String>[];
    
    insights.add('The data shows an overall $trend trend '
        '${change >= 0 ? "increasing" : "decreasing"} by ${change.abs().toStringAsFixed(1)}%.');
    
    if (trend == 'upward') {
      insights.add('This positive trend suggests growth or improvement in the measured metrics.');
    } else if (trend == 'downward') {
      insights.add('This declining trend may require attention to identify root causes.');
    } else {
      insights.add('The stable trend indicates consistent performance over the period.');
    }
    
    return insights;
  }

  static String _generateLineBusinessInsight(String trend, double change) {
    if (trend == 'upward') {
      return 'The positive trend indicates successful growth. '
          'Continue current strategies while monitoring for any signs of slowdown.';
    } else if (trend == 'downward') {
      return 'The declining trend requires immediate attention. '
          'Review recent changes and implement corrective measures.';
    }
    return 'Performance remains stable. Focus on optimization opportunities '
        'to initiate growth.';
  }

  static Map<String, dynamic> _generatePieChartInsights(
    List<dynamic> data, 
    Map<String, dynamic> columnStats,
  ) {
    if (data.isEmpty) return _emptyInsights();

    // Find largest and smallest segments
    double maxValue = 0;
    double total = 0;
    String maxLabel = '';
    double maxPercent = 0;
    
    for (final item in data) {
      final value = (item['value'] as num?)?.toDouble() ?? 0;
      total += value;
      if (value > maxValue) {
        maxValue = value;
        maxLabel = item['label']?.toString() ?? '';
      }
    }
    
    if (total > 0) {
      maxPercent = (maxValue / total) * 100;
    }

    return {
      'title': 'Pie Chart Analysis',
      'description': 'This pie chart shows how different categories contribute to the whole. '
          'Each slice represents a proportion of the total.',
      'largest': {'label': maxLabel, 'value': maxValue, 'percentage': maxPercent},
      'total': total,
      'segments': data.length,
      'insights': _generatePieInsights(maxValue, maxPercent, total, data.length, maxLabel),
      'businessInsight': _generatePieBusinessInsight(maxPercent, maxLabel),
    };
  }

  static List<String> _generatePieInsights(
    double max, 
    double maxPercent, 
    double total,
    int segments,
    String maxLabel,
  ) {
    final insights = <String>[];
    
    insights.add('$maxLabel dominates with ${maxPercent.toStringAsFixed(1)}% of the total.');
    
    if (maxPercent > 50) {
      insights.add('One category holds the majority, indicating potential dependency '
          'on this segment.');
    } else if (segments > 4) {
      insights.add('The distribution is relatively balanced across $segments categories.');
    }
    
    insights.add('The total across all categories is ${total.toStringAsFixed(0)}.');
    
    return insights;
  }

  static String _generatePieBusinessInsight(double maxPercent, String maxLabel) {
    if (maxPercent > 70) {
      return 'Heavy reliance on $maxLabel poses a risk. '
          'Consider diversifying to reduce dependency.';
    } else if (maxPercent > 50) {
      return '$maxLabel is the primary contributor. '
          'Maintain its performance while growing other segments.';
    }
    return 'Well-distributed portfolio across categories. '
        'Focus on optimizing each segment for balanced growth.';
  }

  static Map<String, dynamic> _generateScatterPlotInsights(
    List<dynamic> data, 
    Map<String, dynamic> columnStats,
  ) {
    if (data.isEmpty) return _emptyInsights();

    // Calculate correlation
    double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0, sumY2 = 0;
    int n = 0;
    
    for (final point in data) {
      if (point is Map) {
        final x = (point['x'] as num?)?.toDouble() ?? 0;
        final y = (point['y'] as num?)?.toDouble() ?? 0;
        sumX += x;
        sumY += y;
        sumXY += x * y;
        sumX2 += x * x;
        sumY2 += y * y;
        n++;
      }
    }
    
    double correlation = 0;
    if (n > 1) {
      final denom = (n * sumX2 - sumX * sumX) * (n * sumY2 - sumY * sumY);
      if (denom > 0) {
        correlation = (n * sumXY - sumX * sumY) / denom.sqrt();
      }
    }

    String correlationStrength;
    if (correlation.abs() > 0.7) {
      correlationStrength = 'strong';
    } else if (correlation.abs() > 0.4) {
      correlationStrength = 'moderate';
    } else if (correlation.abs() > 0.2) {
      correlationStrength = 'weak';
    } else {
      correlationStrength = 'no';
    }

    return {
      'title': 'Scatter Plot Analysis',
      'description': 'This scatter plot shows the relationship between two variables. '
          'The pattern reveals how they relate to each other.',
      'correlation': correlation,
      'correlationStrength': correlationStrength,
      'dataPoints': n,
      'insights': _generateScatterInsights(correlation, correlationStrength, n),
      'businessInsight': _generateScatterBusinessInsight(correlation, correlationStrength),
    };
  }

  static List<String> _generateScatterInsights(double correlation, String strength, int n) {
    final insights = <String>[];
    
    insights.add('There is a $strength ${correlation >= 0 ? "positive" : "negative"} '
        'correlation (r = ${correlation.toStringAsFixed(2)}).');
    
    if (correlation.abs() > 0.7) {
      insights.add('Strong correlation suggests one variable can reliably predict the other.');
    } else if (correlation.abs() < 0.2) {
      insights.add('Weak correlation indicates the variables are largely independent.');
    }
    
    insights.add('Analysis based on $n data points.');
    
    return insights;
  }

  static String _generateScatterBusinessInsight(double correlation, String strength) {
    if (correlation.abs() > 0.7) {
      return 'Strong relationship detected. Use this to build predictive models '
          'or identify key drivers of your metrics.';
    } else if (correlation.abs() > 0.4) {
      return 'Moderate relationship exists. Consider additional factors '
          'that might influence the outcome.';
    }
    return 'Limited relationship found. Focus on other variables '
        'for more impactful insights.';
  }

  static Map<String, dynamic> _generateHistogramInsights(
    List<dynamic> data, 
    Map<String, dynamic> columnStats,
  ) {
    if (data.isEmpty) return _emptyInsights();

    // Find distribution characteristics
    double maxCount = 0;
    String maxRange = '';
    double totalCount = 0;
    
    for (final bin in data) {
      final count = (bin['count'] as num?)?.toDouble() ?? 0;
      totalCount += count;
      if (count > maxCount) {
        maxCount = count;
        maxRange = bin['range']?.toString() ?? '';
      }
    }

    return {
      'title': 'Histogram Analysis',
      'description': 'This histogram shows how data is distributed across bins. '
          'It reveals the shape and spread of your data.',
      'peakBin': maxRange,
      'peakCount': maxCount,
      'totalObservations': totalCount,
      'bins': data.length,
      'insights': _generateHistogramInsights2(maxCount, totalCount, data.length, maxRange),
      'businessInsight': _generateHistogramBusinessInsight(maxCount, totalCount),
    };
  }

  static List<String> _generateHistogramInsights2(double max, double total, int bins, String peakBin) {
    final insights = <String>[];
    
    insights.add('Most values cluster in the $peakBin range.');
    
    final avgDensity = total / bins;
    if (max > avgDensity * 2) {
      insights.add('The distribution shows a clear peak, indicating a dominant value range.');
    }
    
    insights.add('Data is distributed across $bins bins with ${total.toInt()} total observations.');
    
    return insights;
  }

  static String _generateHistogramBusinessInsight(double max, double total) {
    final concentration = (max / total * 100).toStringAsFixed(0);
    return 'Data is concentrated ($concentration% in peak bin). '
        'This suggests a typical or expected range that most observations fall into.';
  }

  static Map<String, dynamic> _generateAreaChartInsights(
    List<dynamic> data, 
    Map<String, dynamic> columnStats,
  ) {
    // Similar to line chart but emphasizes volume
    return {
      'title': 'Area Chart Analysis',
      'description': 'This area chart shows cumulative values over time. '
          'The filled area emphasizes the volume or magnitude of trends.',
      'insights': [
        'The shaded area represents cumulative totals over time.',
        'Wider areas indicate periods of higher activity.',
      ],
      'businessInsight': 'Track the area size to understand periods of '
          'maximum impact and plan resources accordingly.',
    };
  }

  static Map<String, dynamic> _generateBoxPlotInsights(
    List<dynamic> data, 
    Map<String, dynamic> columnStats,
  ) {
    return {
      'title': 'Box Plot Analysis',
      'description': 'This box plot shows data distribution through quartiles. '
          'It reveals outliers and the spread of your data.',
      'insights': [
        'The box represents the middle 50% of data (IQR).',
        'The line inside shows the median value.',
        'Points beyond whiskers indicate outliers.',
      ],
      'businessInsight': 'Use box plots to identify unusual values that may '
          'need investigation or correction.',
    };
  }

  static Map<String, dynamic> _generateDefaultInsights(List<dynamic> data) {
    return {
      'title': 'Data Visualization',
      'description': 'This chart displays your data in a visual format '
          'for easier analysis and understanding.',
      'dataPoints': data.length,
      'insights': ['Review the visualization to identify patterns and trends.'],
      'businessInsight': 'Use this visualization to understand your data '
          'and make informed decisions.',
    };
  }

  static Map<String, dynamic> _emptyInsights() {
    return {
      'title': 'No Data',
      'description': 'No data available for analysis.',
      'insights': <String>[],
      'businessInsight': 'Upload or select data to generate insights.',
    };
  }
}

/// Extension for double sqrt
extension on double {
  double sqrt() => math.sqrt(this);
}
