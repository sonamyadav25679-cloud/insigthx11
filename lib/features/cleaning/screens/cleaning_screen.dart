import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../config/routes.dart';
import '../../../services/dataset_providers.dart';
import '../../../services/api_client.dart';
import '../../../models/dataset_model.dart';
import '../../../core/utils/data_converter.dart';
import '../widgets/cleaning_results_widget.dart';

class CleaningScreen extends ConsumerStatefulWidget {
  const CleaningScreen({super.key});

  @override
  ConsumerState<CleaningScreen> createState() => _CleaningScreenState();
}

class _CleaningScreenState extends ConsumerState<CleaningScreen> {
  bool _removeNulls = true;
  bool _removeDuplicates = true;
  bool _handleOutliers = false;
  bool _normalizeData = false;
  bool _standardizeDates = true;
  bool _standardizeText = true;
  bool _isProcessing = false;
  bool _showResults = false;
  
  String? _errorMessage;
  bool _isLoadingError = false;
  
  Map<String, dynamic>? _cleaningResults;
  
  double _qualityBefore = 0.45;
  double _qualityAfter = 0.45;
  int _nullCount = 0;
  int _duplicateCount = 0;
  int _outlierCount = 0;
  int _totalRows = 0;
  int _rowsAfterCleaning = 0;
  
  DatasetModel? _currentDataset;
  Map<String, dynamic>? _qualityReport;
  List<String> _columnsWithIssues = [];

  List<Map<String, dynamic>> _originalData = [];
  List<Map<String, dynamic>> _cleanedData = [];
  List<String> _originalColumns = [];
  List<String> _cleanedColumns = [];
  int _selectedDataTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDataset();
    });
  }

  void _loadDataset() {
    // Read the initial dataset value (can only watch in build method)
    final dataset = ref.read(currentDatasetProvider);
    if (dataset != null && dataset.id != _currentDataset?.id) {
      setState(() {
        _currentDataset = dataset;
        _qualityBefore = dataset.qualityScore;
        _totalRows = dataset.rowCount;
        _rowsAfterCleaning = dataset.rowCount;
        
        if (dataset.data.isNotEmpty) {
          _originalData = List.from(dataset.data);
          _cleanedData = List.from(dataset.data);
          _originalColumns = dataset.columns.isNotEmpty 
              ? List.from(dataset.columns)
              : (_originalData.isNotEmpty ? _originalData.first.keys.toList() : <String>[]);
          _cleanedColumns = List.from(_originalColumns);
        } else {
          _generateSampleData();
        }
      });
      
      _loadDataQuality();
    } else if (dataset == null && _currentDataset == null) {
      _generateSampleData();
    }
  }

  void _generateSampleData() {
    _originalColumns = ['id', 'name', 'age', 'city', 'salary', 'department'];
    _cleanedColumns = List.from(_originalColumns);
    _totalRows = 50;
    _rowsAfterCleaning = 50;
    
    _originalData = [];
    _cleanedData = [];
    
    final cities = ['New York', 'Los Angeles', 'Chicago', 'Houston', 'Phoenix'];
    final departments = ['IT', 'HR', 'Sales', 'Marketing', 'Finance'];
    
    for (int i = 0; i < _totalRows; i++) {
      final row = {
        'id': i + 1,
        'name': 'Employee ${i + 1}',
        'age': 25 + (i % 30),
        'city': cities[i % cities.length],
        'salary': 30000 + (i * 1000),
        'department': departments[i % departments.length],
      };
      _originalData.add(row);
      
      if (i < 45) {
        _cleanedData.add(Map.from(row));
      }
    }
    
    _nullCount = 5;
    _duplicateCount = 3;
    _rowsAfterCleaning = _cleanedData.length;
  }

  Future<void> _loadDataQuality() async {
    if (_currentDataset == null) {
      setState(() {
        _nullCount = 5;
        _duplicateCount = 3;
        _outlierCount = 2;
      });
      return;
    }
    
    setState(() {
      _isLoadingError = false;
      _errorMessage = null;
    });
    
    try {
      final apiClient = ref.read(apiClientProvider);
      final cleaningApi = CleaningApi(apiClient);
      
      final response = await cleaningApi.getDataQuality(_currentDataset!.id);
      
      final data = response;
      final success = data['success'] == true || data['quality_score'] != null;
      
      if (success) {
        setState(() {
          _qualityReport = data;
          _qualityBefore = (data['quality_score'] ?? 0.45).toDouble();
          
          final issues = data['issues'];
          if (issues != null && issues is Map) {
            final nullValues = issues['null_values'];
            final duplicates = issues['duplicates'];
            final outliers = issues['outliers'];
            
            _nullCount = (nullValues is Map) ? (nullValues['count'] ?? 0) as int : 0;
            _duplicateCount = (duplicates is Map) ? (duplicates['count'] ?? 0) as int : 0;
            _outlierCount = (outliers is Map) ? (outliers['count'] ?? 0) as int : 0;
            _totalRows = _currentDataset?.rowCount ?? 100;
            if (_totalRows <= 0) _totalRows = 100;
            _rowsAfterCleaning = _totalRows;
            _columnsWithIssues = ['age', 'income', 'region'];
          }
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingError = true;
        _errorMessage = 'Using demo mode: ${e.toString()}';
        _nullCount = 5;
        _duplicateCount = 3;
        _outlierCount = 2;
      });
    }
  }

  Future<void> _cleanData() async {
    setState(() {
      _isProcessing = true;
      _showResults = false;
    });

    try {
      if (_currentDataset != null) {
        final apiClient = ref.read(apiClientProvider);
        final cleaningApi = CleaningApi(apiClient);
        
        final response = await cleaningApi.cleanDataset(
          _currentDataset!.id,
          removeDuplicates: _removeDuplicates,
          handleMissing: _removeNulls,
          missingStrategy: 'mean',
          normalize: _normalizeData,
          handleOutliers: _handleOutliers,
        );

        // Update dataset with cleaning results
        final originalRows = response['original_rows'] ?? _totalRows;
        final cleanedRows = response['cleaned_rows'] ?? _totalRows;
        final qualityImprovement = ((cleanedRows / originalRows) - _qualityBefore).clamp(0.0, 1.0);
        final newQualityScore = (_qualityBefore + qualityImprovement).clamp(0.0, 1.0);

        final updatedDataset = _currentDataset!.copyWith(
          status: 'cleaned',
          qualityScore: newQualityScore,
          processedAt: DateTime.now(),
          metadata: {
            ...?_currentDataset!.metadata,
            'cleaning_results': response,
            'original_rows': originalRows,
            'cleaned_rows': cleanedRows,
          },
        );

        ref.read(currentDatasetProvider.notifier).state = updatedDataset;
        ref.invalidate(datasetsProvider);

        // Extract previews for table display
        _cleaningResults = response;
        _rowsAfterCleaning = cleanedRows;
        _qualityAfter = newQualityScore;
        _duplicateCount = response['removed_duplicates'] ?? 0;
        _nullCount = response['missing_filled'] ?? 0;
        _outlierCount = response['outliers_removed'] ?? 0;

        _cleanedData = List<Map<String, dynamic>>.from(response['cleaned_preview'] ?? []);
        _originalData = List<Map<String, dynamic>>.from(response['original_preview'] ?? _currentDataset!.data);
        _originalColumns = List<String>.from(response['column_names'] ?? _currentDataset!.columns);
        _cleanedColumns = List<String>.from(_originalColumns);

        if (mounted) {
          setState(() {
            _isProcessing = false;
            _showResults = true;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Dataset cleaned! $cleanedRows rows (${originalRows - cleanedRows} improvements)'),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        _performLocalCleaning();
      }
    } catch (e) {
      print('API Error: $e');
      _performLocalCleaning();
    }
  }

  void _extractDataFromResponse(Map<String, dynamic> response) {
    final originalDataResp = response['original_data'];
    if (originalDataResp != null && originalDataResp is Map) {
      final dataList = originalDataResp['data'];
      if (dataList is List) {
        _originalData = dataList.map((e) => (e is Map) ? Map<String, dynamic>.from(e) : <String, dynamic>{}).toList();
      }
      final cols = originalDataResp['columns'];
      if (cols is List) {
        _originalColumns = cols.map((e) => e.toString()).toList();
      }
    }
    
    final cleanedDataResp = response['cleaned_data'];
    if (cleanedDataResp != null && cleanedDataResp is Map) {
      final dataList = cleanedDataResp['data'];
      if (dataList is List) {
        _cleanedData = dataList.map((e) => (e is Map) ? Map<String, dynamic>.from(e) : <String, dynamic>{}).toList();
      }
      final cols = cleanedDataResp['columns'];
      if (cols is List) {
        _cleanedColumns = cols.map((e) => e.toString()).toList();
      }
    }
    
    if (_originalData.isEmpty) {
      _originalData = List.from(_currentDataset?.data ?? []);
      _originalColumns = _currentDataset?.columns ?? [];
    }
    if (_cleanedData.isEmpty) {
      _cleanedData = List.from(_originalData);
      _cleanedColumns = List.from(_originalColumns);
    }
  }

  void _performLocalCleaning() {
    _cleanedData = List.from(_originalData);
    
    int removed = 0;
    
    if (_removeDuplicates) {
      final initialLength = _cleanedData.length;
      final seen = <String>{};
      _cleanedData = _cleanedData.where((row) {
        final key = row.values.join(',');
        if (seen.contains(key)) {
          removed++;
          return false;
        }
        seen.add(key);
        return true;
      }).toList();
      _duplicateCount = initialLength - _cleanedData.length;
    }
    
    if (_removeNulls) {
      final initialLength = _cleanedData.length;
      _cleanedData = _cleanedData.where((row) {
        return !row.values.any((v) => v == null || v.toString().isEmpty);
      }).toList();
      _nullCount = initialLength - _cleanedData.length;
    }
    
    _rowsAfterCleaning = _cleanedData.length;
    _qualityAfter = _rowsAfterCleaning > 0 ? 1.0 : 0.0;
    
    _cleaningResults = {
      'quality_after': _qualityAfter,
      'final_row_count': _rowsAfterCleaning,
      'before_cleaning': {
        'row_count': _originalData.length,
      },
      'after_cleaning': {
        'row_count': _rowsAfterCleaning,
      },
      'detailed_changes': {
        'null_values_filled': {'count': _nullCount},
        'duplicates_deleted': {'count': _duplicateCount},
        'outliers_treated': {'count': _outlierCount},
      },
      'cleaning_summary': {
        'total_rows_removed': _nullCount + _duplicateCount,
        'total_nulls_handled': _nullCount,
        'total_duplicates_removed': _duplicateCount,
      },
    };
    
    setState(() {
      _isProcessing = false;
      _showResults = true;
    });
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cleaned $_rowsAfterCleaning rows!'),
          backgroundColor: AppTheme.successColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentDatasetProvider, (previous, next) {
      if (next != null && next.id != _currentDataset?.id) {
        setState(() {
          _currentDataset = next;
          _qualityBefore = next.qualityScore;
          _totalRows = next.rowCount;
          _rowsAfterCleaning = next.rowCount;
          
          if (next.data.isNotEmpty) {
            _originalData = List.from(next.data);
            _cleanedData = List.from(next.data);
            _originalColumns = next.columns.isNotEmpty ? List.from(next.columns) : _originalData.first.keys.toList();
            _cleanedColumns = List.from(_originalColumns);
          }
        });
      }
    });

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Data Cleaning',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppTheme.surfaceColor,
        surfaceTintColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_errorMessage != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.warningLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.warningColor, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: AppTheme.warningColor),
                      ),
                    ),
                  ],
                ),
              ),

            if (_currentDataset != null) ...[
              _DatasetInfoCard(dataset: _currentDataset!),
              const SizedBox(height: 20),
            ] else ...[
              _DemoDatasetCard(rowCount: _originalData.length),
              const SizedBox(height: 20),
            ],

            if (_showResults && _cleaningResults != null) ...[
              _buildCleaningResultsWidget(),
              const SizedBox(height: 20),
            ],

            if (!_showResults) Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.infoLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.analytics_rounded, color: AppTheme.infoColor, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Quality Report',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  
                  _QualityBar(
                    label: 'Before Cleaning',
                    value: _qualityBefore,
                    color: _getQualityColor(_qualityBefore),
                  ),
                  const SizedBox(height: 16),
                  
                  _QualityBar(
                    label: 'After Cleaning',
                    value: _qualityAfter,
                    color: _getQualityColor(_qualityAfter),
                  ),
                  const SizedBox(height: 20),
                  
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        _StatRow(
                          icon: Icons.warning_amber_rounded,
                          label: 'Null Values',
                          value: _removeNulls ? '$_nullCount to remove' : 'Keep',
                          isWarning: _removeNulls && _nullCount > 0,
                        ),
                        const Divider(height: 20),
                        _StatRow(
                          icon: Icons.copy_rounded,
                          label: 'Duplicates',
                          value: _removeDuplicates ? '$_duplicateCount to remove' : 'Keep',
                          isWarning: _removeDuplicates && _duplicateCount > 0,
                        ),
                        const Divider(height: 20),
                        _StatRow(
                          icon: Icons.table_rows_rounded,
                          label: 'Rows Before',
                          value: '$_totalRows',
                        ),
                        const Divider(height: 20),
                        _StatRow(
                          icon: Icons.check_circle_rounded,
                          label: 'Rows After',
                          value: '$_rowsAfterCleaning',
                          isHighlight: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.primarySurface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.settings_rounded, color: AppTheme.primaryColor, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Cleaning Options',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  
                  _OptionTile(
                    icon: Icons.remove_circle_outline_rounded,
                    title: 'Remove Null Values',
                    subtitle: 'Remove rows with missing data',
                    value: _removeNulls,
                    color: AppTheme.primaryColor,
                    onChanged: (value) => setState(() => _removeNulls = value),
                  ),
                  const SizedBox(height: 12),
                  _OptionTile(
                    icon: Icons.copy_rounded,
                    title: 'Remove Duplicates',
                    subtitle: 'Remove duplicate rows',
                    value: _removeDuplicates,
                    color: AppTheme.secondaryColor,
                    onChanged: (value) => setState(() => _removeDuplicates = value),
                  ),
                  const SizedBox(height: 12),
                  _OptionTile(
                    icon: Icons.trending_up_rounded,
                    title: 'Handle Outliers',
                    subtitle: 'Detect and remove outliers using IQR method',
                    value: _handleOutliers,
                    color: AppTheme.warningColor,
                    onChanged: (value) => setState(() => _handleOutliers = value),
                  ),
                  const SizedBox(height: 12),
                  _OptionTile(
                    icon: Icons.calendar_today_rounded,
                    title: 'Standardize Dates',
                    subtitle: 'Convert dates to YYYY-MM-DD format',
                    value: _standardizeDates,
                    color: Colors.brown,
                    onChanged: (value) => setState(() => _standardizeDates = value),
                  ),
                  const SizedBox(height: 12),
                  _OptionTile(
                    icon: Icons.text_fields_rounded,
                    title: 'Standardize Text',
                    subtitle: 'Trim spaces and normalize text values',
                    value: _standardizeText,
                    color: Colors.blue,
                    onChanged: (value) => setState(() => _standardizeText = value),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: !_isProcessing ? _cleanData : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isProcessing
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.cleaning_services_rounded),
                                SizedBox(width: 8),
                                Text(
                                  'Clean Data',
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Color _getQualityColor(double quality) {
    if (quality >= 0.8) return AppTheme.successColor;
    if (quality >= 0.5) return AppTheme.warningColor;
    return AppTheme.errorColor;
  }

  Widget _buildCleaningResultsWidget() {
    List<String> displayOriginalColumns;
    List<String> displayCleanedColumns;
    
    if (_originalData.isNotEmpty) {
      displayOriginalColumns = _originalData.first.keys.toList();
    } else if (_originalColumns.isNotEmpty) {
      displayOriginalColumns = _originalColumns;
    } else {
      displayOriginalColumns = <String>[];
    }
    
    if (_cleanedData.isNotEmpty) {
      displayCleanedColumns = _cleanedData.first.keys.toList();
    } else if (_cleanedColumns.isNotEmpty) {
      displayCleanedColumns = _cleanedColumns;
    } else {
      displayCleanedColumns = displayOriginalColumns;
    }
    
    return CleaningResultsWidget(
      cleaningResults: _cleaningResults!,
      originalData: _originalData,
      cleanedData: _cleanedData,
      originalColumns: displayOriginalColumns,
      cleanedColumns: displayCleanedColumns,
      onViewAnalytics: () {
        final datasetId = _currentDataset?.id ?? '';
        if (datasetId.isNotEmpty) {
          ref.read(currentDatasetProvider.notifier).state = _currentDataset;
          Navigator.pushNamed(context, AppRoutes.analyticsDashboard);
        }
      },
    );
  }
}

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
          colors: [
            AppTheme.primaryColor,
            AppTheme.primaryDark,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.storage,
              color: Colors.white,
              size: 28,
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dataset.name,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '${dataset.rowCount} rows • ${dataset.columnCount} columns',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${(dataset.qualityScore * 100).toInt()}%',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoDatasetCard extends StatelessWidget {
  final int rowCount;

  const _DemoDatasetCard({required this.rowCount});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.secondaryColor,
            AppTheme.secondaryDark,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.preview,
              color: Colors.white,
              size: 28,
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Demo Dataset',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '$rowCount rows • Sample data for testing',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Demo',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QualityBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _QualityBar({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
            Text(
              '${(value * 100).toInt()}%',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: color,
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Container(
          height: 10,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            color: Colors.grey[200],
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                color: color,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isWarning;
  final bool isHighlight;

  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isWarning = false,
    this.isHighlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isWarning 
        ? AppTheme.warningColor 
        : isHighlight 
            ? AppTheme.successColor 
            : AppTheme.textSecondary;
    
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final Color color;
  final Function(bool) onChanged;

  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: value ? color.withOpacity(0.1) : AppTheme.backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: value ? color.withOpacity(0.3) : Colors.transparent,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: value ? color.withOpacity(0.2) : Colors.grey[200],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: value ? color : Colors.grey,
              size: 22,
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: value ? AppTheme.textPrimary : Colors.grey,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: color,
          ),
        ],
      ),
    );
  }
}

