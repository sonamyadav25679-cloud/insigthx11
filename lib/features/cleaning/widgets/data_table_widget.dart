import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// A reusable data table widget for displaying dataset columns and rows.
/// 
/// [columns] - List of column names
/// [data] - List of data rows as maps
/// [enableSearch] - Whether to show a search bar (not implemented, handled externally)
class DataTableWidget extends StatelessWidget {
  final List<String> columns;
  final List<Map<String, dynamic>> data;
  final bool enableSearch;

  const DataTableWidget({
    super.key,
    required this.columns,
    required this.data,
    this.enableSearch = false,
  });

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        child: const Center(child: Text('No data available')),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(AppTheme.primaryColor.withValues(alpha: 0.1)),
            columns: columns.map((col) => DataColumn(
              label: SizedBox(
                width: 120,
                child: Text(
                  col,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )).toList(),
            rows: data.map((row) => DataRow(
              cells: columns.map((col) => DataCell(
                SizedBox(
                  width: 120,
                  child: Text(
                    row[col]?.toString() ?? 'null',
                    style: const TextStyle(fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )).toList(),
            )).toList(),
          ),
        ),
      ),
    );
  }
}
