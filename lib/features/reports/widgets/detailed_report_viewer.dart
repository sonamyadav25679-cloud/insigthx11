import 'package:flutter/material.dart';

class DetailedReportViewer extends StatefulWidget {
  final Map<String, dynamic> reportData;

  const DetailedReportViewer({
    super.key,
    required this.reportData,
  });

  @override
  State<DetailedReportViewer> createState() => _DetailedReportViewerState();
}

class _DetailedReportViewerState extends State<DetailedReportViewer>
    with SingleTickerProviderStateMixin {

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  Widget build(BuildContext context) {

    final content = widget.reportData['content'] ?? widget.reportData;

    return Column(
      children: [

        TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: "Overview"),
            Tab(text: "Cleaning"),
            Tab(text: "Analysis"),
            Tab(text: "Prediction"),
          ],
        ),

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [

              _overview(content),
              _cleaning(content),
              _analysis(content),
              _prediction(content),

            ],
          ),
        ),
      ],
    );
  }

  /// OVERVIEW TAB
  Widget _overview(Map content) {

    final dataset = content["dataset_info"] ?? {};

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [

          _header(content),

          const SizedBox(height: 20),

          _infoCard("Dataset Name", dataset["file_name"] ?? "Unknown"),
          _infoCard("Total Rows", "${dataset["total_rows"] ?? 0}"),
          _infoCard("Total Columns", "${dataset["total_columns"] ?? 0}"),
          _infoCard("Missing Values", "${dataset["missing_values"] ?? 0}"),
          _infoCard("Duplicate Rows", "${dataset["duplicate_rows"] ?? 0}"),

          const SizedBox(height: 20),

          _statistics(content["statistics"] ?? {}),

        ],
      ),
    );
  }

  /// HEADER
  Widget _header(Map content) {

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [

          Text(
            content["report_name"] ?? "Report",
            style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          Text(
            "Generated: ${content["generated_at"] ?? ""}",
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  /// DATASET INFO
  Widget _infoCard(String title, String value) {

    return Card(
      child: ListTile(
        title: Text(title),
        trailing: Text(
          value,
          style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.blue),
        ),
      ),
    );
  }

  /// STATISTICS
  Widget _statistics(Map stats) {

    if (stats.isEmpty) {
      return const Text("No statistics available");
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: stats.entries.map((entry) {

        Map col = entry.value;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                Text(
                  entry.key,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 10),

                Wrap(
                  spacing: 10,
                  children: [

                    _chip("Mean", col["mean"]),
                    _chip("Median", col["median"]),
                    _chip("Min", col["min"]),
                    _chip("Max", col["max"]),
                    _chip("Std", col["std"]),

                  ],
                )
              ],
            ),
          ),
        );

      }).toList(),
    );
  }

  Widget _chip(String label, dynamic value) {

    return Chip(
      label: Text("$label : ${value ?? "N/A"}"),
    );
  }

  /// CLEANING TAB
  Widget _cleaning(Map content) {

    final clean = content["cleaning_info"] ?? {};

    if (clean.isEmpty) {
      return const Center(child: Text("No Cleaning Data"));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [

        _cleanRow("Original Rows", clean["original_rows"]),
        _cleanRow("After Cleaning", clean["cleaned_rows"]),
        _cleanRow("Duplicates Removed", clean["removed_duplicates"]),
        _cleanRow("Missing Filled", clean["missing_filled"]),
        _cleanRow("Outliers Removed", clean["outliers_removed"]),
      ],
    );
  }

  Widget _cleanRow(String label, dynamic value) {

    return Card(
      child: ListTile(
        title: Text(label),
        trailing: Text("$value"),
      ),
    );
  }

  /// ANALYSIS TAB
  Widget _analysis(Map content) {

    final summary = content["summary"] ?? {};
    final insights = content["insights"]?["all_insights"] ?? 
                     content["section_10_insights"]?["insights_by_type"] ?? 
                     <dynamic>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary metrics
          _metric("Total Records", summary["total_records"]),
          
          const SizedBox(height: 20),
          
          // Insights section
          if (insights.isNotEmpty) ...[
            const Text(
              "Key Insights",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...insights.take(5).map<Widget>((insight) {
              final title = insight is Map ? insight['title']?.toString() ?? 'Insight' : insight.toString();
              final description = insight is Map ? insight['description']?.toString() ?? '' : '';
              final impact = insight is Map ? insight['impact']?.toString() ?? 'medium' : 'medium';
              
              return _insightCard(title, description, impact);
            }),
          ] else
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _metric("Total Records", summary["total_records"]),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Insight card widget
  Widget _insightCard(String title, String description, String impact) {
    Color impactColor;
    IconData impactIcon;
    
    switch (impact.toLowerCase()) {
      case 'high':
        impactColor = Colors.red;
        impactIcon = Icons.warning_amber_rounded;
        break;
      case 'medium':
        impactColor = Colors.orange;
        impactIcon = Icons.info_outline;
        break;
      default:
        impactColor = Colors.green;
        impactIcon = Icons.check_circle_outline;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(impactIcon, color: impactColor, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// PREDICTION TAB
  Widget _prediction(Map content) {

    final stats = content["summary"] ?? {};

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [

        _metric("Mean", stats["mean"]),
        _metric("Median", stats["median"]),
        _metric("Standard Deviation", stats["std"]),
        _metric("Minimum", stats["min"]),
        _metric("Maximum", stats["max"]),

      ],
    );
  }

  Widget _metric(String title, dynamic value) {

    return Card(
      child: ListTile(
        title: Text(title),
        trailing: Text(
          "${value ?? "N/A"}",
          style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.green),
        ),
      ),
    );
  }
}