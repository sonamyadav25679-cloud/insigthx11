import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../config/routes.dart';
import '../../../services/dataset_providers.dart';
import '../../../services/api_client.dart';
import '../../../models/dataset_model.dart';

class SimpleCleaningScreen extends ConsumerStatefulWidget {
  const SimpleCleaningScreen({super.key});

  @override
  ConsumerState<SimpleCleaningScreen> createState() => _SimpleCleaningScreenState();
}

class _SimpleCleaningScreenState extends ConsumerState<SimpleCleaningScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  DatasetModel? _dataset;
  List<Map<String, dynamic>> _originalData = [];
  List<Map<String, dynamic>> _cleanedData = [];
  List<String> _columns = [];
  int _originalRows = 0;
  int _cleanedRows = 0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDataset();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadDataset() {
    final dataset = ref.watch(currentDatasetProvider);
    if (dataset != null && dataset.id != _dataset?.id) {
      _dataset = dataset;
      _performCleaning();
    }
  }

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    await _performCleaning();
    setState(() => _isLoading = false);
  }

  Future<void> _performCleaning() async {
    if (_dataset == null) return;

    setState(() => _isLoading = true);

    try {
      final apiClient = ref.read(apiClientProvider);
      
      // Get original data preview
      final originalResponse = await apiClient.get('/api/v1/datasets/${_dataset!.id}/preview?limit=100');
      final originalPreviewData = originalResponse.data['preview_data'] as List? ?? [];
      
      // Get cleaned data
      final response = await apiClient.post(
        '/api/v1/cleaning/clean/${_dataset!.id}',
        data: {
          'remove_duplicates': true,
          'handle_missing': true,
          'standardize_text': true,
          'standardize_dates': true,
          'remove_outliers': false,
        },
      );

      final data = response.data as Map<String, dynamic>;
      
      setState(() {
        _originalRows = data['original_rows'] ?? 0;
        _cleanedRows = data['cleaned_rows'] ?? 0;
        _cleanedData = List<Map<String, dynamic>>.from(data['cleaned_preview'] ?? []);
        _originalData = List<Map<String, dynamic>>.from(originalPreviewData);
        _columns = List<String>.from(data['column_names'] ?? _dataset!.columns);
      });

      // Update dataset model
      final updatedDataset = _dataset!.copyWith(
        status: 'cleaned',
        qualityScore: 0.85,
        metadata: data,
      );
      ref.read(currentDatasetProvider.notifier).state = updatedDataset;

    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cleaning failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> _filterData(List<Map<String, dynamic>> data, String query) {
    if (query.isEmpty) return data;
    return data.where((row) =>
      row.values.any((value) => value.toString().toLowerCase().contains(query.toLowerCase()))
    ).toList();
  }

  @override
  Widget build(BuildContext context) {
    final watchedDataset = ref.watch(currentDatasetProvider);
    
    if (watchedDataset != null && watchedDataset.id != _dataset?.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _dataset = watchedDataset;
        _performCleaning();
      });
    }

    if (_dataset == null || _isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cleaning')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final filteredOriginal = _filterData(_originalData, _searchQuery);
    final filteredCleaned = _filterData(_cleanedData, _searchQuery);

    return Scaffold(
      appBar: AppBar(
        title: Text('${_dataset!.name} - Cleaning'),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(text: 'Original ($_originalRows)'),
            Tab(text: 'Cleaned ($_cleanedRows)'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Stats Header
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            color: Colors.grey[100],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildStatCard('Original', '$_originalRows', Colors.grey[700]!),
                const SizedBox(width: 24),
                Icon(Icons.arrow_forward, color: Colors.green, size: 28),
                const SizedBox(width: 24),
                _buildStatCard('Cleaned', '$_cleanedRows', Colors.green),
              ],
            ),
          ),
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                hintText: 'Search in dataset...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          // Data Tabs
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Original Data Tab
                _buildDataTable(filteredOriginal, 'Original Data'),
                // Cleaned Data Tab
                _buildDataTable(filteredCleaned, 'Cleaned Data'),
              ],
            ),
          ),
          // Navigate to Analytics Button
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showNavigateToAnalyticsDialog(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.analytics),
                label: const Text('Proceed to Analytics Dashboard'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showNavigateToAnalyticsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.analytics, color: Colors.orange, size: 28),
            SizedBox(width: 12),
            Expanded(child: Text('Go to Analytics?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Data cleaning completed successfully!'),
              const SizedBox(height: 12),
              _buildInfoRow('Original Rows', '$_originalRows'),
              _buildInfoRow('Cleaned Rows', '$_cleanedRows'),
              _buildInfoRow('Rows Removed', '${_originalRows - _cleanedRows}'),
              const SizedBox(height: 12),
              const Text('Proceed to Analytics Dashboard to view insights and visualizations?'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, AppRoutes.analytics);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            icon: const Icon(Icons.arrow_forward, color: Colors.white),
            label: const Text('Go to Analytics', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _buildDataTable(List<Map<String, dynamic>> data, String title) {
    if (data.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.table_chart, size: 48, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text('No data available', style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.table_chart, color: AppTheme.primaryColor, size: 20),
                const SizedBox(width: 8),
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('${data.length} rows', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(Colors.grey[100]),
                  dataRowMinHeight: 36,
                  dataRowMaxHeight: 36,
                  columnSpacing: 20,
                  horizontalMargin: 12,
                  border: TableBorder.all(color: Colors.grey[300]!, width: 0.5),
                  columns: _columns.map((col) => DataColumn(
                    label: Text(
                      col.toString(),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  )).toList(),
                  rows: data.map((row) => DataRow(
                    cells: _columns.map((col) => DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(
                          row[col]?.toString() ?? '',
                          style: const TextStyle(fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    )).toList(),
                  )).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
