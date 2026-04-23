import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class CleaningResultsWidget extends StatefulWidget {
  final Map<String, dynamic> cleaningResults;
  final List<Map<String, dynamic>> originalData;
  final List<Map<String, dynamic>> cleanedData;
  final List<String> originalColumns;
  final List<String> cleanedColumns;
  final VoidCallback onViewAnalytics;

  const CleaningResultsWidget({
    super.key,
    required this.cleaningResults,
    required this.originalData,
    required this.cleanedData,
    required this.originalColumns,
    required this.cleanedColumns,
    required this.onViewAnalytics,
  });

  @override
  State<CleaningResultsWidget> createState() =>
      _CleaningResultsWidgetState();
}

class _CleaningResultsWidgetState
    extends State<CleaningResultsWidget>
    with SingleTickerProviderStateMixin {

  late TabController _tabController;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Get cleaning statistics from new response format
  int get originalRows => widget.cleaningResults['original_rows'] ?? widget.originalData.length;
  int get cleanedRows => widget.cleaningResults['cleaned_rows'] ?? widget.cleanedData.length;
  int get removedDuplicates => widget.cleaningResults['removed_duplicates'] ?? 0;
  int get missingFilled => widget.cleaningResults['missing_filled'] ?? 0;
  int get outliersRemoved => widget.cleaningResults['outliers_removed'] ?? 0;
  int get dateStandardized => widget.cleaningResults['date_standardized'] ?? 0;
  int get textTrimmed => widget.cleaningResults['text_trimmed'] ?? 0;
  int get categoricalNormalized => widget.cleaningResults['categorical_normalized'] ?? 0;
  int get numericConverted => widget.cleaningResults['numeric_converted'] ?? 0;
  int get totalChanges => widget.cleaningResults['total_changes'] ?? 0;
  
  // Get cleaning changes list
  List<Map<String, dynamic>> get cleaningChanges {
    final changes = widget.cleaningResults['cleaning_changes'];
    if (changes is List) {
      return changes.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  // Filtered Data
  List<Map<String, dynamic>> _filterData(List<Map<String, dynamic>> data) {
    if (_searchQuery.isEmpty) return data;
    return data.where((row) {
      return row.values.any((value) =>
          value.toString().toLowerCase().contains(_searchQuery.toLowerCase()));
    }).toList();
  }

  // Get change type for highlighting
  String? _getChangeType(int rowIndex, String column) {
    for (var change in cleaningChanges) {
      if (change['row'] == rowIndex && change['column'] == column) {
        final action = change['action']?.toString() ?? '';
        if (action.contains('Missing')) return 'missing';
        if (action.contains('Outlier')) return 'outlier';
        if (action.contains('trimmed') || action.contains('normalized') || action.contains('converted')) return 'text';
        if (action.contains('Date')) return 'date';
      }
    }
    return null;
  }

  // Check if cell was changed
  bool _isChanged(int index, String column) {
    if (index >= widget.originalData.length ||
        index >= widget.cleanedData.length) return false;

    return widget.originalData[index][column]?.toString() !=
        widget.cleanedData[index][column]?.toString();
  }

  // Download CSV
  Future<void> _downloadCSV() async {
    List<List<dynamic>> rows = [];
    rows.add(widget.cleanedColumns);

    for (var row in widget.cleanedData) {
      rows.add(widget.cleanedColumns.map((c) => row[c]).toList());
    }

    String csv = const ListToCsvConverter().convert(rows);

    final dir = await getApplicationDocumentsDirectory();
    final file = File("${dir.path}/cleaned_data.csv");
    await file.writeAsString(csv);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Downloaded to ${file.path}")),
      );
    }
  }

  // Build Table
  Widget _buildTable(
      List<String> columns,
      List<Map<String, dynamic>> rows,
      {bool highlight = false, bool showRowNumbers = false}) {

    // Get columns from first row if not provided
    if (columns.isEmpty && rows.isNotEmpty) {
      columns = rows.first.keys.toList();
    }
    
    // If rows is empty, show message
    if (rows.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No rows to display',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    // Get actual columns from the first row of data
    final actualColumns = rows.isNotEmpty ? rows.first.keys.toList() : <String>[];
    
    if (actualColumns.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.table_chart_outlined, size: 48, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No data available',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    // Filter the data
    final filtered = _filterData(rows);
    final preview = filtered.take(100).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (rows.length > 100)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              "Showing first 100 of ${rows.length} rows",
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(Colors.blue.shade50),
                border: TableBorder.all(color: Colors.grey.shade300, width: 1),
                columnSpacing: 20,
                horizontalMargin: 12,
                columns: actualColumns
                    .map((c) => DataColumn(
                          label: Text(
                            c,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ))
                    .toList(),
                rows: List.generate(preview.length, (index) {
                  final row = preview[index];
                  // Ensure row has all columns
                  final rowData = <String, dynamic>{};
                  for (final col in actualColumns) {
                    rowData[col] = row.containsKey(col) ? row[col] : null;
                  }
                  return DataRow(
                    color: WidgetStateProperty.all(
                      index.isEven ? Colors.white : Colors.grey.shade50,
                    ),
                    cells: [
                      if (showRowNumbers)
                        DataCell(Text(
                          '${index + 1}',
                          style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                        )),
                      ...actualColumns.map((col) {
                        final changed = highlight && _isChanged(index, col);
                        final changeType = highlight ? _getChangeType(index, col) : null;
                        
                        Color? highlightColor;
                        if (changeType == 'missing') {
                          highlightColor = Colors.yellow.withOpacity(0.5);
                        } else if (changeType == 'outlier') {
                          highlightColor = Colors.red.withOpacity(0.3);
                        } else if (changeType == 'text') {
                          highlightColor = Colors.blue.withOpacity(0.2);
                        } else if (changed) {
                          highlightColor = Colors.yellow.withOpacity(0.3);
                        }
                        
                        return DataCell(
                          Container(
                            color: highlightColor,
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                            child: Text(
                              rowData[col]?.toString() ?? "",
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Build Summary Card with detailed statistics
  Widget _buildSummaryCard() {
    final hasChanges = totalChanges > 0 || removedDuplicates > 0 || 
                      missingFilled > 0 || outliersRemoved > 0 || 
                      (originalRows != cleanedRows);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: hasChanges 
              ? [Colors.green.shade50, Colors.blue.shade50] 
              : [Colors.grey.shade100, Colors.blue.shade50],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cleaning_services, color: hasChanges ? Colors.green.shade700 : Colors.grey.shade600),
              const SizedBox(width: 8),
              Text(
                hasChanges ? "Cleaning Summary" : "Data Status",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: hasChanges ? Colors.green.shade700 : Colors.grey.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Before → After
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatBox("Original Rows", "$originalRows", Colors.red),
              Icon(Icons.arrow_forward, color: hasChanges ? Colors.green : Colors.grey),
              _buildStatBox("Cleaned Rows", "$cleanedRows", Colors.green),
            ],
          ),
          const SizedBox(height: 20),
          
          // Detailed Statistics
          Text(
            "Changes Made:",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 12),
          
          // Statistics Grid
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (removedDuplicates > 0)
                _buildDetailChip(Icons.copy, "$removedDuplicates duplicates removed", Colors.purple),
              if (missingFilled > 0)
                _buildDetailChip(Icons.edit, "$missingFilled missing values filled", Colors.orange),
              if (outliersRemoved > 0)
                _buildDetailChip(Icons.trending_up, "$outliersRemoved outliers removed", Colors.red),
              if (textTrimmed > 0)
                _buildDetailChip(Icons.content_cut, "$textTrimmed text trimmed", Colors.blue),
              if (categoricalNormalized > 0)
                _buildDetailChip(Icons.text_format, "$categoricalNormalized categories normalized", Colors.teal),
              if (numericConverted > 0)
                _buildDetailChip(Icons.numbers, "$numericConverted numbers converted", Colors.indigo),
              if (dateStandardized > 0)
                _buildDetailChip(Icons.calendar_today, "$dateStandardized dates standardized", Colors.brown),
              if (!hasChanges)
                Chip(
                  avatar: Icon(Icons.check_circle, color: Colors.green, size: 18),
                  label: const Text("Already clean!"),
                  backgroundColor: Colors.green.shade50,
                ),
            ],
          ),
          
          if (totalChanges > 0) ...[
            const SizedBox(height: 12),
            Text(
              "Total Changes: $totalChanges",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.green.shade700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatBox(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        Text(
          value,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text("rows", style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
      ],
    );
  }

  Widget _buildDetailChip(IconData icon, String label, Color color) {
    return Chip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(label, style: TextStyle(fontSize: 12)),
      backgroundColor: color.withOpacity(0.1),
    );
  }

  // Build Cleaning Change Log Panel
  Widget _buildChangeLogPanel() {
    final changes = cleaningChanges;
    
    if (changes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 48, color: Colors.green.shade400),
            const SizedBox(height: 16),
            Text(
              'No changes recorded',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Your data was already clean!',
              style: TextStyle(color: Colors.grey[500], fontSize: 14),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: changes.length,
      itemBuilder: (context, index) {
        final change = changes[index];
        final action = change['action']?.toString() ?? '';
        
        Color actionColor;
        IconData actionIcon;
        
        if (action.contains('Missing')) {
          actionColor = Colors.orange;
          actionIcon = Icons.edit;
        } else if (action.contains('Outlier')) {
          actionColor = Colors.red;
          actionIcon = Icons.trending_up;
        } else if (action.contains('Duplicate')) {
          actionColor = Colors.purple;
          actionIcon = Icons.copy;
        } else if (action.contains('trimmed') || action.contains('normalized') || action.contains('converted')) {
          actionColor = Colors.blue;
          actionIcon = Icons.text_format;
        } else if (action.contains('Date')) {
          actionColor = Colors.brown;
          actionIcon = Icons.calendar_today;
        } else {
          actionColor = Colors.grey;
          actionIcon = Icons.change_circle;
        }

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: actionColor.withOpacity(0.2),
              child: Icon(actionIcon, color: actionColor, size: 20),
            ),
            title: Text(
              "Row ${change['row']} → ${change['column']}",
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  action,
                  style: TextStyle(color: actionColor, fontSize: 12),
                ),
                if (change['original_value'] != null && change['original_value'] != 'REMOVED')
                  Text(
                    "${change['original_value']} → ${change['cleaned_value']}",
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
              ],
            ),
            isThreeLine: true,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // HEADER
          Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 28),
              SizedBox(width: 8),
              Text(
                "Cleaning Complete!",
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold),
              ),
              Spacer(),
              ElevatedButton.icon(
                onPressed: _downloadCSV,
                icon: Icon(Icons.download, size: 18),
                label: Text("Download CSV"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
              )
            ],
          ),

          SizedBox(height: 20),

          // SUMMARY CARD
          _buildSummaryCard(),

          SizedBox(height: 20),

          // SEARCH BAR
          TextField(
            decoration: InputDecoration(
              hintText: "Search in table...",
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onChanged: (value) {
              setState(() => _searchQuery = value);
            },
          ),

          SizedBox(height: 20),

          // TABS
          TabBar(
            controller: _tabController,
            labelColor: Colors.green,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Colors.green,
            isScrollable: true,
            tabs: [
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.cleaning_services, size: 18),
                    SizedBox(width: 6),
                    Text("Cleaned (${cleanedRows})"),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.history, size: 18),
                    SizedBox(width: 6),
                    Text("Original (${originalRows})"),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.compare_arrows, size: 18),
                    SizedBox(width: 6),
                    Text("Side by Side"),
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.list_alt, size: 18),
                    SizedBox(width: 6),
                    Text("Change Log (${totalChanges})"),
                  ],
                ),
              ),
            ],
          ),

          SizedBox(
            height: 400,
            child: TabBarView(
              controller: _tabController,
              children: [
                // CLEANED TABLE
                _buildTable(
                  widget.cleanedColumns,
                  widget.cleanedData,
                  highlight: true,
                ),

                // ORIGINAL TABLE
                _buildTable(
                  widget.originalColumns,
                  widget.originalData,
                  showRowNumbers: false,
                ),

                // SIDE BY SIDE
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text("Original", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                          ),
                          Expanded(
                            child: _buildTable(
                              widget.originalColumns,
                              widget.originalData,
                              showRowNumbers: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text("Cleaned", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                          ),
                          Expanded(
                            child: _buildTable(
                              widget.cleanedColumns,
                              widget.cleanedData,
                              highlight: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // CHANGE LOG
                _buildChangeLogPanel(),
              ],
            ),
          ),

          SizedBox(height: 20),

          // LEGEND
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegendItem("Yellow", "Missing filled"),
                SizedBox(width: 16),
                _buildLegendItem("Red", "Outlier removed"),
                SizedBox(width: 16),
                _buildLegendItem("Blue", "Text normalized"),
              ],
            ),
          ),

          SizedBox(height: 20),

          // VIEW ANALYTICS BUTTON
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.onViewAnalytics,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text("View Analytics"),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String color, String label) {
    Color bgColor;
    if (color == "Yellow") bgColor = Colors.yellow.withOpacity(0.5);
    else if (color == "Red") bgColor = Colors.red.withOpacity(0.3);
    else bgColor = Colors.blue.withOpacity(0.2);

    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: bgColor,
            border: Border.all(color: Colors.grey.shade400),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 12)),
      ],
    );
  }
}


