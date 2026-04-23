import 'package:flutter/material.dart';

/// ===============================================================
/// SECTION INTRODUCTIONS (Auto by Section Type)
/// ===============================================================

enum AnalyticsSection {
  upload,
  cleaning,
  analytics,
  prediction,
  report,
}

class AnalyticsIntroductions {
  static String getIntro(AnalyticsSection section) {
    switch (section) {
      case AnalyticsSection.upload:
        return 'This section displays your original uploaded dataset. '
            'It helps verify file structure, preview records, and confirm '
            'successful upload before processing begins.';
      case AnalyticsSection.cleaning:
        return 'Data cleaning improves quality by removing duplicates, '
            'handling missing values, correcting formats, and managing outliers. '
            'Clean data ensures accurate analytics and predictions.';
      case AnalyticsSection.analytics:
        return 'Analytics reveals patterns, trends, and insights from your data. '
            'Different charts help visualize comparisons, distributions, and relationships.';
      case AnalyticsSection.prediction:
        return 'Machine Learning models learn patterns from historical data '
            'to forecast future outcomes. Model performance metrics show reliability.';
      case AnalyticsSection.report:
        return 'The final report combines upload details, cleaning summary, '
            'analytics insights, and prediction results into one structured document.';
    }
  }
}

/// ===============================================================
/// PREDICTION EXPLANATIONS
/// ===============================================================

class PredictionExplanations {
  static String explainConfidence(double accuracy) {
    if (accuracy >= 0.9) {
      return 'Very High Confidence (Model performs extremely well).';
    } else if (accuracy >= 0.8) {
      return 'High Confidence (Predictions are reliable).';
    } else if (accuracy >= 0.7) {
      return 'Good Confidence (Acceptable performance).';
    } else if (accuracy >= 0.6) {
      return 'Moderate Confidence (Can improve with more data).';
    } else {
      return 'Low Confidence (Consider better features or more data).';
    }
  }

  static String explainModel(String modelType) {
    const descriptions = {
      'linear_regression':
          'Finds linear relationship between variables. Best for numeric predictions.',
      'logistic_regression':
          'Used for classification (Yes/No or category predictions).',
      'decision_tree':
          'Makes decisions step-by-step like a flowchart.',
      'random_forest':
          'Combines multiple decision trees for better accuracy.',
      'gradient_boosting':
          'Builds models sequentially to reduce prediction errors.',
      'xgboost':
          'Optimized gradient boosting algorithm known for speed and performance.',
      'neural_network':
          'Uses layered nodes to capture complex relationships.',
    };

    return descriptions[modelType] ??
        'This model learns patterns from historical data to make predictions.';
  }
}

/// ===============================================================
/// CHART EXPLANATIONS
/// ===============================================================

class ChartExplanations {
  static String getChartIntro(String chartType) {
    switch (chartType) {
      case 'bar_chart':
        return 'Bar Chart compares values across categories.';
      case 'line_chart':
        return 'Line Chart shows trends over time.';
      case 'pie_chart':
        return 'Pie Chart represents parts of a whole.';
      case 'scatter_plot':
        return 'Scatter Plot shows relationship between two numeric variables.';
      case 'histogram':
        return 'Histogram displays distribution of numeric values.';
      default:
        return 'This chart visualizes your dataset.';
    }
  }

  static Map<String, String> generateBasicInsights(
      List<Map<String, dynamic>> data) {
    if (data.isEmpty) {
      return {
        "highest": "N/A",
        "lowest": "N/A",
        "average": "N/A",
        "range": "N/A",
      };
    }

    double highest = double.negativeInfinity;
    double lowest = double.infinity;
    double sum = 0;

    for (var item in data) {
      final value =
          (item['value'] ?? item['count'] ?? 0).toDouble();

      sum += value;
      if (value > highest) highest = value;
      if (value < lowest) lowest = value;
    }

    double avg = sum / data.length;

    return {
      "highest": highest.toStringAsFixed(2),
      "lowest": lowest.toStringAsFixed(2),
      "average": avg.toStringAsFixed(2),
      "range": (highest - lowest).toStringAsFixed(2),
    };
  }
}

/// ===============================================================
/// CLEANING EXPLANATIONS
/// ===============================================================

class CleaningExplanations {
  static String buildCleaningSummary({
    required int missing,
    required int duplicates,
    required int outliers,
  }) {
    List<String> changes = [];

    if (missing > 0) {
      changes.add('$missing missing values handled');
    }
    if (duplicates > 0) {
      changes.add('$duplicates duplicates removed');
    }
    if (outliers > 0) {
      changes.add('$outliers outliers treated');
    }

    if (changes.isEmpty) {
      return 'No cleaning was required. Dataset quality is high.';
    }

    return 'Cleaning performed: ${changes.join(', ')}.';
  }
}

/// ===============================================================
/// DATA TERMINOLOGY TOOLTIP SYSTEM
/// ===============================================================

class DataDictionary {
  static const Map<String, String> terms = {
    "mean":
        "Average value of dataset.",
    "median":
        "Middle value after sorting.",
    "std":
        "Standard deviation measures data spread.",
    "correlation":
        "Measures relationship between two variables (-1 to +1).",
    "accuracy":
        "Percentage of correct predictions.",
    "rmse":
        "Root Mean Square Error (lower is better).",
    "mae":
        "Mean Absolute Error (lower is better).",
    "r2_score":
        "R-squared value (0 to 1, higher is better).",
    "outliers":
        "Extreme values significantly different from others.",
    "duplicates":
        "Repeated records in dataset.",
    "missing":
        "Null or empty values.",
  };

  static String? getMeaning(String key) {
    return terms[key.toLowerCase()];
  }
}

/// ===============================================================
/// TOOLTIP WIDGET
/// ===============================================================

class InfoTooltip extends StatelessWidget {
  final String term;

  const InfoTooltip({super.key, required this.term});

  @override
  Widget build(BuildContext context) {
    final explanation = DataDictionary.getMeaning(term);
    if (explanation == null) return const SizedBox.shrink();

    return Tooltip(
      message: explanation,
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(
        Icons.info_outline,
        size: 16,
        color: Colors.grey,
      ),
    );
  }
}

/// ===============================================================
/// EDUCATIONAL INFO CARD
/// ===============================================================

class EducationalCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  const EducationalCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: const TextStyle(height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}