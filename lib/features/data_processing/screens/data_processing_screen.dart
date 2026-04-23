import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../config/routes.dart';
import '../../../services/dataset_providers.dart';
import '../../../services/api_client.dart';
import '../../../models/dataset_model.dart';

class DataProcessingScreen extends ConsumerStatefulWidget {
  const DataProcessingScreen({super.key});

  @override
  ConsumerState<DataProcessingScreen> createState() => _DataProcessingScreenState();
}

class _DataProcessingScreenState extends ConsumerState<DataProcessingScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isProcessing = false;
  Map<String, dynamic>? _processResult;
  
  DatasetModel? _currentDataset;
  List<Map<String, dynamic>> _originalData = [];
  List<Map<String, dynamic>> _cleanedData = [];
  List<String> _columns = [];
  String? _selectedTargetColumn;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _loadDataset();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadDataset() {
    _currentDataset = ref.read(currentDatasetProvider);
    if (_currentDataset != null) {
      setState(() {
        _columns = _currentDataset!.columns;
        if (_columns.isNotEmpty) {
          _selectedTargetColumn = _columns.first;
        }
      });
    }
  }

  Future<void> _processDataset() async {
    if (_currentDataset == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No dataset selected. Please upload a file first.'),
          backgroundColor: AppTheme.warningColor,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      final apiClient = ref.read(apiClientProvider);
      final processApi = ProcessApi(apiClient);
      
      final response = await processApi.processDataset(
        datasetId: _currentDataset!.id,
        targetColumn: _selectedTargetColumn,
      );

      setState(() {
        _processResult = response;
        
        // Extract original data
        final originalDataSection = response['original_data'];
        if (originalDataSection != null && originalDataSection is Map) {
          final dataList = originalDataSection['data'];
          if (dataList is List) {
            _originalData = dataList.map((item) {
              if (item is Map) {
                return Map<String, dynamic>.from(item);
              }
              return <String, dynamic>{};
            }).toList();
          }
          
          final cols = originalDataSection['columns'];
          if (cols is List) {
            _columns = cols.map((c) => c.toString()).toList();
          }
        }
        
        // Extract cleaned data
        final cleanedDataSection = response['cleaned_data'];
        if (cleanedDataSection != null && cleanedDataSection is Map) {
          final dataList = cleanedDataSection['data'];
          if (dataList is List) {
            _cleanedData = dataList.map((item) {
              if (item is Map) {
                return Map<String, dynamic>.from(item);
              }
              return <String, dynamic>{};
            }).toList();
          }
        }
        
        _isProcessing = false;
      });
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error processing data: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentDatasetProvider, (previous, next) {
      if (next != null && next.id != _currentDataset?.id) {
        setState(() {
          _currentDataset = next;
          _columns = next.columns;
          if (_columns.isNotEmpty) {
            _selectedTargetColumn = _columns.first;
          }
        });
      }
    });

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Data Processing & Analytics',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppTheme.surfaceColor,
        surfaceTintColor: Colors.transparent,
        bottom: _processResult != null
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                labelColor: AppTheme.primaryColor,
                unselectedLabelColor: Colors.grey,
                indicatorColor: AppTheme.primaryColor,
                tabs: const [
                  Tab(text: '1. Original Data'),
                  Tab(text: '2. Cleaning'),
                  Tab(text: '3. Cleaned Data'),
                  Tab(text: '4. Analytics'),
                  Tab(text: '5. Prediction'),
                  Tab(text: '6. Full Report'),
                ],
              )
            : null,
      ),
      body: _processResult == null 
          ? _buildProcessingSetup()
          : TabBarView(
              controller: _tabController,
              children: [
                _buildOriginalDataTab(),
                _buildCleaningTab(),
                _buildCleanedDataTab(),
                _buildAnalyticsTab(),
                _buildPredictionTab(),
                _buildFullReportTab(),
              ],
            ),
    );
  }

  Widget _buildProcessingSetup() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_currentDataset != null) ...[
            _DatasetInfoCard(dataset: _currentDataset!),
            const SizedBox(height: 20),
          ] else ...[
            _NoDatasetCard(),
            const SizedBox(height: 20),
          ],
          _ProcessHeaderCard(),
          const SizedBox(height: 20),
          if (_columns.isNotEmpty) ...[
            _TargetColumnSelector(
              columns: _columns,
              selectedColumn: _selectedTargetColumn,
              onChanged: (value) {
                setState(() {
                  _selectedTargetColumn = value;
                });
              },
            ),
            const SizedBox(height: 20),
          ],
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isProcessing || _currentDataset == null 
                  ? null 
                  : _processDataset,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isProcessing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.play_arrow_rounded),
                        SizedBox(width: 8),
                        Text(
                          'Start Processing',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // =============== TAB 1: ORIGINAL DATA ===============
  Widget _buildOriginalDataTab() {
    final originalSummary = _processResult!['original_summary'] as Map<String, dynamic>?;
    final nullCounts = originalSummary?['null_counts'] as Map<String, dynamic>? ?? {};
    final columns = originalSummary?['column_names'] as List<dynamic>? ?? [];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: 'Original Dataset Summary',
            icon: Icons.upload_file,
            color: AppTheme.primaryColor,
          ),
          const SizedBox(height: 16),
          
          // Summary Cards
          Row(
            children: [
              _StatCard(
                title: 'Total Rows',
                value: '${originalSummary?['total_rows'] ?? 0}',
                icon: Icons.table_rows,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 12),
              _StatCard(
                title: 'Total Columns',
                value: '${originalSummary?['total_columns'] ?? 0}',
                icon: Icons.view_column,
                color: AppTheme.secondaryColor,
              ),
              const SizedBox(width: 12),
              _StatCard(
                title: 'Duplicates',
                value: '${originalSummary?['duplicate_count'] ?? 0}',
                icon: Icons.copy_all,
                color: AppTheme.warningColor,
              ),
            ],
          ),
          const SizedBox(height: 20),
          
          // Column Details
          _SectionHeader(
            title: 'Column Details',
            icon: Icons.view_list,
            color: AppTheme.infoColor,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: columns.map((col) {
                final nullCount = nullCounts[col.toString()] ?? 0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          col.toString(),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Nulls: $nullCount',
                          style: TextStyle(
                            color: (nullCount as int) > 0 
                                ? AppTheme.warningColor 
                                : AppTheme.successColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
          
          // Full Data Table
          _SectionHeader(
            title: 'Complete Original Data',
            icon: Icons.table_chart,
            color: AppTheme.successColor,
          ),
          const SizedBox(height: 12),
          _FullDataTable(columns: _columns, data: _originalData),
        ],
      ),
    );
  }

  // =============== TAB 2: CLEANING ===============
  Widget _buildCleaningTab() {
    final cleaningReport = _processResult!['cleaning_report'] as Map<String, dynamic>?;
    final operations = cleaningReport?['cleaning_operations'] as List<dynamic>? ?? [];
    final beforeAfter = cleaningReport?['before_after_comparison'] as Map<String, dynamic>?;
    final duplicatesRemoved = cleaningReport?['duplicates_removed'] as List<dynamic>? ?? [];
    final missingFilled = cleaningReport?['missing_values_filled'] as Map<String, dynamic>? ?? {};
    final spacesTrimmed = cleaningReport?['spaces_trimmed'] as Map<String, dynamic>? ?? {};
    final specialChars = cleaningReport?['special_chars_removed'] as Map<String, dynamic>? ?? {};
    final columnsRenamed = cleaningReport?['columns_renamed'] as Map<String, dynamic>? ?? {};

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: 'Cleaning Operations Log',
            icon: Icons.cleaning_services,
            color: AppTheme.warningColor,
          ),
          const SizedBox(height: 16),
          
          // Before vs After Comparison
          if (beforeAfter != null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Before vs After Comparison',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  _ComparisonRow(
                    label: 'Rows',
                    before: '${beforeAfter['rows']?['before'] ?? 0}',
                    after: '${beforeAfter['rows']?['after'] ?? 0}',
                    change: '-${beforeAfter['rows']?['removed'] ?? 0}',
                  ),
                  _ComparisonRow(
                    label: 'Null Values',
                    before: '${beforeAfter['nulls']?['before'] ?? 0}',
                    after: '${beforeAfter['nulls']?['after'] ?? 0}',
                    change: '-${beforeAfter['nulls']?['handled'] ?? 0}',
                  ),
                  _ComparisonRow(
                    label: 'Duplicates',
                    before: '${beforeAfter['duplicates']?['before'] ?? 0}',
                    after: '${beforeAfter['duplicates']?['after'] ?? 0}',
                    change: '-${beforeAfter['duplicates']?['removed'] ?? 0}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
          
          // Cleaning Operations
          ...operations.map((op) => _OperationCard(
            type: op['type'] ?? 'unknown',
            count: op['count'] ?? 0,
            description: op['description'] ?? '',
          )),
          
          const SizedBox(height: 20),
          
          // Detailed Changes
          if (columnsRenamed.isNotEmpty) ...[
            _SectionHeader(
              title: 'Column Names Changed',
              icon: Icons.drive_file_rename_outline,
              color: AppTheme.infoColor,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: columnsRenamed.entries.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Text('${e.key} ', style: const TextStyle(fontWeight: FontWeight.w500)),
                      const Icon(Icons.arrow_forward, size: 16),
                      Text(' ${e.value}', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w600)),
                    ],
                  ),
                )).toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],
          
          if (missingFilled.isNotEmpty) ...[
            _SectionHeader(
              title: 'Missing Values Filled',
              icon: Icons.edit_note,
              color: AppTheme.warningColor,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: missingFilled.entries.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w500)),
                      ),
                      Text('Filled ${e.value['count']} with ${e.value['filled_with']}',
                          style: TextStyle(color: AppTheme.warningColor)),
                    ],
                  ),
                )).toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],
          
          if (duplicatesRemoved.isNotEmpty) ...[
            _SectionHeader(
              title: 'Duplicate Rows Removed (${duplicatesRemoved.length})',
              icon: Icons.delete_outline,
              color: AppTheme.errorColor,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(12),
              ),
              constraints: const BoxConstraints(maxHeight: 200),
              child: SingleChildScrollView(
                child: Column(
                  children: duplicatesRemoved.asMap().entries.map((e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      'Row ${e.key + 1}: ${e.value.toString().substring(0, e.value.toString().length > 50 ? 50 : e.value.toString().length)}...',
                      style: const TextStyle(fontSize: 12),
                    ),
                  )).toList(),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =============== TAB 3: CLEANED DATA ===============
  Widget _buildCleanedDataTab() {
    final cleaningReport = _processResult!['cleaning_report'] as Map<String, dynamic>?;
    final afterSummary = cleaningReport?['after_summary'] as Map<String, dynamic>?;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: 'Cleaned Dataset Summary',
            icon: Icons.check_circle,
            color: AppTheme.successColor,
          ),
          const SizedBox(height: 16),
          
          Row(
            children: [
              _StatCard(
                title: 'Final Rows',
                value: '${afterSummary?['total_rows'] ?? 0}',
                icon: Icons.table_rows,
                color: AppTheme.successColor,
              ),
              const SizedBox(width: 12),
              _StatCard(
                title: 'Final Columns',
                value: '${afterSummary?['total_columns'] ?? 0}',
                icon: Icons.view_column,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 12),
              _StatCard(
                title: 'Remaining Nulls',
                value: '${afterSummary?['null_counts']?.values.fold<int>(0, (sum, v) => sum + (v as int)) ?? 0}',
                icon: Icons.hourglass_empty,
                color: AppTheme.warningColor,
              ),
            ],
          ),
          const SizedBox(height: 20),
          
          _SectionHeader(
            title: 'Complete Cleaned Data',
            icon: Icons.table_chart,
            color: AppTheme.infoColor,
          ),
          const SizedBox(height: 12),
          _FullDataTable(columns: _columns, data: _cleanedData),
        ],
      ),
    );
  }

  // =============== TAB 4: ANALYTICS ===============
  Widget _buildAnalyticsTab() {
    final analytics = _processResult!['analytics'] as Map<String, dynamic>?;
    final graphs = analytics?['graphs'] as List<dynamic>? ?? [];
    final explanations = analytics?['graph_explanations'] as List<dynamic>? ?? [];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: 'Analytics & Visualizations',
            icon: Icons.analytics,
            color: AppTheme.secondaryColor,
          ),
          const SizedBox(height: 16),
          
          if (graphs.isEmpty)
            Container(
              padding: const EdgeInsets.all(40),
              child: const Center(child: Text('No analytics available')),
            )
          else
            ...graphs.asMap().entries.map((entry) {
              final index = entry.key;
              final graph = entry.value as Map<String, dynamic>;
              final explanation = index < explanations.length 
                  ? explanations[index] as Map<String, dynamic>?
                  : null;
              
              return Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: _GraphCard(
                  type: graph['type'] ?? 'unknown',
                  title: graph['title'] ?? 'Graph',
                  data: graph['data'] ?? [],
                  stats: graph['statistics'] as Map<String, dynamic>?,
                  explanation: explanation,
                ),
              );
            }),
        ],
      ),
    );
  }

  // =============== TAB 5: PREDICTION ===============
  Widget _buildPredictionTab() {
    final prediction = _processResult!['prediction'] as Map<String, dynamic>?;
    final metrics = prediction?['metrics'] as Map<String, dynamic>? ?? {};
    final predValues = prediction?['predicted_values'] as Map<String, dynamic>? ?? {};

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: 'Prediction Results',
            icon: Icons.auto_graph,
            color: AppTheme.primaryDark,
          ),
          const SizedBox(height: 16),
          
          // Model Info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(label: 'Target Column', value: prediction?['target_column']?.toString() ?? 'N/A'),
                _InfoRow(label: 'Model Type', value: prediction?['model_type']?.toString() ?? 'N/A'),
                _InfoRow(label: 'Rows Used', value: prediction?['total_rows_used']?.toString() ?? 'N/A'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          
          // Metrics
          if (metrics.isNotEmpty) ...[
            const Text('Performance Metrics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: metrics.entries.map((e) => _InfoRow(
                  label: e.key.toString().replaceAll('_', ' ').toUpperCase(),
                  value: e.value?.toString() ?? 'N/A',
                )).toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],
          
          // Predicted Values Summary
          if (predValues.isNotEmpty) ...[
            const Text('Predicted Values Summary', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _InfoRow(label: 'Mean', value: predValues['mean']?.toString() ?? 'N/A'),
                  _InfoRow(label: 'Above Average', value: '${predValues['above_average_count'] ?? 0} (${predValues['above_average_percent'] ?? 0}%)'),
                  _InfoRow(label: 'Below Average', value: '${predValues['below_average_count'] ?? 0} (${predValues['below_average_percent'] ?? 0}%)'),
                  if (predValues['min_prediction'] != null)
                    _InfoRow(label: 'Min Prediction', value: predValues['min_prediction'].toString()),
                  if (predValues['max_prediction'] != null)
                    _InfoRow(label: 'Max Prediction', value: predValues['max_prediction'].toString()),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
          
          // Explanation
          _SectionHeader(
            title: 'Prediction Explanation',
            icon: Icons.description,
            color: AppTheme.infoColor,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.infoLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.infoColor.withValues(alpha: 0.3)),
            ),
            child: Text(
              prediction?['explanation']?.toString() ?? 'No explanation available',
              style: const TextStyle(height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  // =============== TAB 6: FULL REPORT ===============
  Widget _buildFullReportTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: 'Complete Data Processing Report',
            icon: Icons.summarize,
            color: AppTheme.primaryColor,
          ),
          const SizedBox(height: 20),
          
          // Report sections would go here
          // For now, show that all data is in the other tabs
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('This report contains:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                SizedBox(height: 12),
                Text('1. Original Data Summary'),
                Text('2. Detailed Cleaning Log'),
                Text('3. Before vs After Comparison'),
                Text('4. Complete Cleaned Dataset'),
                Text('5. Analytics Graphs & Explanations'),
                Text('6. Prediction Results & Explanation'),
                SizedBox(height: 16),
                Text('Navigate through the tabs above to view each section in detail.'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          
          // Export Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Report export feature coming soon!')),
                );
              },
              icon: const Icon(Icons.download),
              label: const Text('Export Report'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============== HELPER WIDGETS ===============

class _DatasetInfoCard extends StatelessWidget {
  final DatasetModel dataset;
  const _DatasetInfoCard({required this.dataset});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primaryColor, AppTheme.primaryDark],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.storage, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dataset.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                const SizedBox(height: 4),
                Text('${dataset.rowCount} rows • ${dataset.columnCount} columns', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoDatasetCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: AppTheme.surfaceColor, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Container(padding: const EdgeInsets.all(16), decoration: const BoxDecoration(color: AppTheme.warningLight, shape: BoxShape.circle), child: const Icon(Icons.folder_open, color: AppTheme.warningColor, size: 36)),
          const SizedBox(height: 16),
          Text('No Dataset Selected', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Upload a dataset to start processing', style: TextStyle(color: Colors.grey[500], fontSize: 14)),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => Navigator.pushNamed(context, AppRoutes.dataUpload),
            icon: const Icon(Icons.upload_file),
            label: const Text('Upload Dataset'),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _ProcessHeaderCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppTheme.secondaryColor, AppTheme.secondaryColor.withValues(alpha: 0.8)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.auto_fix_high, color: Colors.white, size: 28)), const Spacer()]),
          const SizedBox(height: 16),
          const Text('Complete Data Processing', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('Full transparency: Original data, cleaning log, analytics, prediction', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14)),
        ],
      ),
    );
  }
}

class _TargetColumnSelector extends StatelessWidget {
  final List<String> columns;
  final String? selectedColumn;
  final ValueChanged<String?> onChanged;
  const _TargetColumnSelector({required this.columns, required this.selectedColumn, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppTheme.surfaceColor, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Target Column for Prediction', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: columns.contains(selectedColumn) ? selectedColumn : null,
            decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14)),
            items: columns.map((col) => DropdownMenuItem(value: col, child: Text(col))).toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  const _SectionHeader({required this.title, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  const _StatCard({required this.title, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          ],
        ),
      ),
    );
  }
}

class _FullDataTable extends StatelessWidget {
  final List<String> columns;
  final List<Map<String, dynamic>> data;
  const _FullDataTable({required this.columns, required this.data});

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
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AppTheme.primaryColor.withValues(alpha: 0.1)),
          columns: columns.map((col) => DataColumn(
            label: SizedBox(
              width: 120,
              child: Text(col, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  final String label;
  final String before;
  final String after;
  final String change;
  const _ComparisonRow({required this.label, required this.before, required this.after, required this.change});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis, maxLines: 1)),
          Expanded(child: Text(before, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, maxLines: 1)),
          const Flexible(child: Icon(Icons.arrow_forward, size: 16)),
          Expanded(child: Text(after, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, maxLines: 1)),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppTheme.successColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
              child: Text(change, style: TextStyle(color: AppTheme.successColor, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis, maxLines: 1),
            ),
          ),
        ],
      ),
    );
  }
}

class _OperationCard extends StatelessWidget {
  final String type;
  final int count;
  final String description;
  const _OperationCard({required this.type, required this.count, required this.description});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color color;
    
    switch (type) {
      case 'duplicate_removal':
        icon = Icons.copy_all;
        color = AppTheme.warningColor;
        break;
      case 'missing_values':
        icon = Icons.edit_note;
        color = AppTheme.infoColor;
        break;
      case 'spaces_trimming':
        icon = Icons.content_cut;
        color = AppTheme.secondaryColor;
        break;
      case 'column_renaming':
        icon = Icons.drive_file_rename_outline;
        color = AppTheme.primaryColor;
        break;
      case 'special_chars_removal':
        icon = Icons.remove_circle_outline;
        color = AppTheme.errorColor;
        break;
      default:
        icon = Icons.check_circle;
        color = AppTheme.successColor;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('$count items affected', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GraphCard extends StatelessWidget {
  final String type;
  final String title;
  final List<dynamic> data;
  final Map<String, dynamic>? stats;
  final Map<String, dynamic>? explanation;
  
  const _GraphCard({
    required this.type,
    required this.title,
    required this.data,
    this.stats,
    this.explanation,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getGraphColor().withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  type.toUpperCase(),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _getGraphColor()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
            ],
          ),
          const SizedBox(height: 16),
          
          // Graph visualization
          _buildVisualization(),
          const SizedBox(height: 16),
          
          // Stats
          if (stats != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: stats!.entries.map((e) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${e.key}: ${e.value}', style: const TextStyle(fontSize: 12)),
              )).toList(),
            ),
            const SizedBox(height: 16),
          ],
          
          // Explanation
          if (explanation != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.infoLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    explanation!['interpretation']?.toString() ?? '',
                    style: const TextStyle(height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVisualization() {
    if (data.isEmpty) {
      return Container(
        height: 100,
        alignment: Alignment.center,
        child: const Text('No data'),
      );
    }

    if (type == 'distribution' || type == 'bar_chart') {
      return SizedBox(
        height: 100,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: data.take(10).map((item) {
            final count = (item['count'] ?? 0).toDouble();
            final maxCount = data.map((d) => (d['count'] ?? 0).toDouble()).reduce((a, b) => a > b ? a : b);
            final height = maxCount > 0 ? (count / maxCount) * 80 : 0;
            
            return Tooltip(
              message: '${item['range'] ?? item['category']}: ${item['count']}',
              child: Container(
                width: 24,
                height: height > 5 ? height : 5,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: _getGraphColor(),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            );
          }).toList(),
        ),
      );
    }

    if (type == 'pie_chart') {
      return Wrap(
        spacing: 16,
        runSpacing: 8,
        children: data.take(6).map((item) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: _getGraphColor(),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 6),
              Text('${item['category']}: ${item['percentage'] ?? item['count']}', style: const TextStyle(fontSize: 12)),
            ],
          );
        }).toList(),
      );
    }

    if (type == 'correlation_heatmap') {
      return Column(
        children: data.take(5).map((item) {
          final corr = (item['correlation'] ?? 0).toDouble();
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text('${item['var1']} ↔ ${item['var2']}', style: const TextStyle(fontSize: 12))),
                Text(
                  corr.toStringAsFixed(3),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: corr > 0 ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      );
    }

    if (type == 'trend') {
      return Container(
        height: 80,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(Icons.show_chart, color: AppTheme.successColor),
            const SizedBox(width: 12),
            Text('${data.length} data points', style: const TextStyle(fontSize: 14)),
          ],
        ),
      );
    }

    return Container(
      height: 80,
      alignment: Alignment.center,
      child: Text('Graph type: $type'),
    );
  }

  Color _getGraphColor() {
    switch (type) {
      case 'distribution': return AppTheme.primaryColor;
      case 'bar_chart': return AppTheme.secondaryColor;
      case 'pie_chart': return AppTheme.warningColor;
      case 'correlation_heatmap': return AppTheme.infoColor;
      case 'trend': return AppTheme.successColor;
      default: return AppTheme.primaryColor;
    }
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: Colors.grey[600]), overflow: TextOverflow.ellipsis, maxLines: 1),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600), textAlign: TextAlign.end, overflow: TextOverflow.ellipsis, maxLines: 1),
          ),
        ],
      ),
    );
  }
}
