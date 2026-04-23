import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../config/routes.dart';
import '../../../services/dashboard_providers.dart' as dashboard;
import '../../../services/dataset_providers.dart';
import '../../../models/dataset_model.dart';

/// Clean Dashboard View - Mobile-friendly dashboard showing uploaded datasets and cleaning status
class CleanDashboardView extends ConsumerStatefulWidget {
  const CleanDashboardView({super.key});

  @override
  ConsumerState<CleanDashboardView> createState() => _CleanDashboardViewState();
}

class _CleanDashboardViewState extends ConsumerState<CleanDashboardView> {
  // Cleaning statistics (these would come from the cleaning results)
  int _originalRows = 0;
  int _cleanedRows = 0;
  int _duplicatesRemoved = 0;
  int _missingFilled = 0;
  int _outliersRemoved = 0;
  int _textCleaned = 0;
  bool _hasCleaningData = false;

  @override
  void initState() {
    super.initState();
    _loadCleaningData();
  }

  void _loadCleaningData() {
    final currentDataset = ref.read(currentDatasetProvider);
    if (currentDataset != null) {
      // Simulate cleaning data - in real app this would come from the cleaning results
      setState(() {
        _originalRows = currentDataset.rowCount;
        _cleanedRows = currentDataset.rowCount;
        _duplicatesRemoved = 3;
        _missingFilled = 5;
        _outliersRemoved = 2;
        _textCleaned = 8;
        _hasCleaningData = currentDataset.metadata != null;
        
        // If metadata has cleaning info, use it
        if (currentDataset.metadata != null) {
          final meta = currentDataset.metadata!;
          _duplicatesRemoved = meta['duplicates_removed'] ?? _duplicatesRemoved;
          _missingFilled = meta['missing_filled'] ?? _missingFilled;
          _outliersRemoved = meta['outliers_removed'] ?? _outliersRemoved;
          _textCleaned = meta['text_cleaned'] ?? _textCleaned;
          _originalRows = meta['original_rows'] ?? _originalRows;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final datasetsAsync = ref.watch(dashboard.datasetsProvider);
    final currentDataset = ref.watch(currentDatasetProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: () async {
          ref.invalidate(dashboard.datasetsProvider);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    _buildHeader(),
                    const SizedBox(height: 24),
                    
                    // Dataset Overview Section
                    _buildDatasetOverviewSection(currentDataset, datasetsAsync),
                    const SizedBox(height: 24),
                    
                    // Cleaning Summary Section (Only show if there's data)
                    if (currentDataset != null && _hasCleaningData)
                      _buildCleaningSummarySection(),
                    
// Dataset Statistics Section
                    if (currentDataset != null) ...[
                      _buildDatasetStatisticsSection(currentDataset),
                      const SizedBox(height: 24),
                    ],
                    
                    // Data Preview Section - Show uploaded table data
                    if (currentDataset != null && currentDataset.data.isNotEmpty) ...[
                      _buildDataPreviewSection(currentDataset),
                      const SizedBox(height: 24),
                    ],
                    
                    // Quick Actions
                    _buildQuickActionsSection(currentDataset),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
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
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.dashboard_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Clean Dashboard',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Your data at a glance',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDatasetOverviewSection(DatasetModel? currentDataset, AsyncValue<List<DatasetModel>> datasetsAsync) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Text(
                'Dataset Overview',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            datasetsAsync.when(
              data: (datasets) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.primarySurface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${datasets.length} datasets',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ),
        const SizedBox(height: 16),
        
        // Main Dataset Card
        if (currentDataset != null)
          _buildMainDatasetCard(currentDataset)
        else
          _buildEmptyDatasetCard(datasetsAsync),
      ],
    );
  }

  Widget _buildMainDatasetCard(DatasetModel dataset) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        children: [
          // Dataset Info Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primaryColor.withValues(alpha: 0.1),
                  AppTheme.primarySurface,
                ],
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _getFileIcon(dataset.type),
                    color: AppTheme.primaryColor,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dataset.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _buildInfoChip(
                            Icons.table_rows_rounded,
                            '${dataset.rowCount} rows',
                            AppTheme.infoColor,
                          ),
                          _buildInfoChip(
                            Icons.view_column_rounded,
                            '${dataset.columnCount} cols',
                            AppTheme.secondaryColor,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildStatusBadge(dataset.status),
              ],
            ),
          ),
          
          // Quality Score Section
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Data Quality Score',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getQualityColor(dataset.qualityScore).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        dataset.qualityLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: _getQualityColor(dataset.qualityScore),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildQualityProgressBar(dataset.qualityScore),
                const SizedBox(height: 20),
                
                // Column Types
                Row(
                  children: [
                    Expanded(
                      child: _buildColumnTypeCard(
                        'Numeric',
                        '${dataset.numericColumns.length}',
                        Icons.numbers_rounded,
                        AppTheme.infoColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildColumnTypeCard(
                        'Categorical',
                        '${dataset.categoricalColumns.length}',
                        Icons.category_rounded,
                        AppTheme.secondaryColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyDatasetCard(AsyncValue<List<DatasetModel>> datasetsAsync) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(
          color: AppTheme.borderColor,
          width: 2,
          strokeAlign: BorderSide.strokeAlignInside,
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.primarySurface,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_upload_outlined,
              color: AppTheme.primaryColor,
              size: 48,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'No Dataset Selected',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Upload and clean your data to see it here',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          datasetsAsync.when(
            data: (datasets) => datasets.isEmpty
                ? ElevatedButton.icon(
                    onPressed: () => Navigator.pushNamed(context, AppRoutes.dataUpload),
                    icon: const Icon(Icons.upload_file_rounded),
                    label: const Text('Upload Dataset'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: () {
                      // Show dataset picker
                    },
                    icon: const Icon(Icons.folder_open_rounded),
                    label: Text('Select from ${datasets.length} datasets'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
            loading: () => const CircularProgressIndicator(),
            error: (_, __) => ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.dataUpload),
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('Upload Dataset'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    IconData icon;
    
    switch (status.toLowerCase()) {
      case 'completed':
      case 'cleaned':
        color = AppTheme.successColor;
        icon = Icons.check_circle_rounded;
        break;
      case 'processing':
        color = AppTheme.warningColor;
        icon = Icons.hourglass_empty_rounded;
        break;
      case 'failed':
        color = AppTheme.errorColor;
        icon = Icons.error_rounded;
        break;
      default:
        color = AppTheme.textTertiary;
        icon = Icons.pending_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            status.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQualityProgressBar(double quality) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${(quality * 100).toInt()}%',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              _getQualityMessage(quality),
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: quality,
            minHeight: 12,
            backgroundColor: AppTheme.borderColor,
            valueColor: AlwaysStoppedAnimation<Color>(
              _getQualityColor(quality),
            ),
          ),
        ),
      ],
    );
  }

  Color _getQualityColor(double quality) {
    if (quality >= 0.8) return AppTheme.successColor;
    if (quality >= 0.5) return AppTheme.warningColor;
    return AppTheme.errorColor;
  }

  String _getQualityMessage(double quality) {
    if (quality >= 0.8) return 'Excellent quality!';
    if (quality >= 0.5) return 'Good quality';
    return 'Needs cleaning';
  }

  Widget _buildColumnTypeCard(String title, String count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== CLEANING SUMMARY SECTION ====================
  
  Widget _buildCleaningSummarySection() {
    final totalChanges = _duplicatesRemoved + _missingFilled + _outliersRemoved + _textCleaned;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Cleaning Summary',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        
        // Before → After Comparison
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppTheme.successLight,
                AppTheme.infoLight,
              ],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBeforeAfterBox('Before', '$_originalRows', 'rows', AppTheme.errorColor),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: AppTheme.successColor,
                  size: 20,
                ),
              ),
              _buildBeforeAfterBox('After', '$_cleanedRows', 'rows', AppTheme.successColor),
            ],
          ),
        ),
        const SizedBox(height: 16),
        
        // Cleaning Actions Grid
        const Text(
          'Changes Made:',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_duplicatesRemoved > 0)
              _buildCleaningChip(
                Icons.copy_rounded,
                '$_duplicatesRemoved duplicates removed',
                Colors.purple,
              ),
            if (_missingFilled > 0)
              _buildCleaningChip(
                Icons.edit_rounded,
                '$_missingFilled missing values filled',
                Colors.orange,
              ),
            if (_outliersRemoved > 0)
              _buildCleaningChip(
                Icons.trending_up_rounded,
                '$_outliersRemoved outliers removed',
                Colors.red,
              ),
            if (_textCleaned > 0)
              _buildCleaningChip(
                Icons.text_format_rounded,
                '$_textCleaned text cleaned',
                Colors.blue,
              ),
            if (totalChanges == 0)
              _buildCleaningChip(
                Icons.check_circle_rounded,
                'Already clean!',
                AppTheme.successColor,
              ),
          ],
        ),
        
        const SizedBox(height: 16),
        
        // Total Changes Summary
        if (totalChanges > 0)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.successColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.successColor.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.successColor.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.auto_fix_high_rounded,
                    color: AppTheme.successColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Improvements',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      Text(
                        '$totalChanges issues resolved',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.successColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildBeforeAfterBox(String label, String value, String unit, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color.withValues(alpha: 0.8),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          unit,
          style: TextStyle(
            fontSize: 12,
            color: color.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildCleaningChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== DATASET STATISTICS SECTION ====================
  
  Widget _buildDatasetStatisticsSection(DatasetModel dataset) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Dataset Details',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: AppTheme.cardShadow,
          ),
          child: Column(
            children: [
              _buildDetailRow(Icons.storage_rounded, 'File Type', dataset.type.toUpperCase()),
              const Divider(height: 24),
              _buildDetailRow(
                Icons.calendar_today_rounded, 
                'Created', 
                _formatDate(dataset.createdAt),
              ),
              if (dataset.processedAt != null) ...[
                const Divider(height: 24),
                _buildDetailRow(
                  Icons.check_circle_outline_rounded, 
                  'Processed', 
                  _formatDate(dataset.processedAt!),
                ),
              ],
              if (dataset.columns.isNotEmpty) ...[
                const Divider(height: 24),
                _buildDetailRow(
                  Icons.view_column_rounded, 
                  'Columns', 
                  '${dataset.columns.length} total',
                ),
              ],
            ],
          ),
        ),
        
        // Column Names (if available)
        if (dataset.columns.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppTheme.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Column Names',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: dataset.columns.take(10).map((col) {
                    final isNumeric = dataset.numericColumns.contains(col);
                    final isCategorical = dataset.categoricalColumns.contains(col);
                    
                    Color chipColor = AppTheme.textTertiary;
                    if (isNumeric) chipColor = AppTheme.infoColor;
                    if (isCategorical) chipColor = AppTheme.secondaryColor;
                    
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: chipColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        col,
                        style: TextStyle(
                          fontSize: 12,
                          color: chipColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (dataset.columns.length > 10)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '+${dataset.columns.length - 10} more columns',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textTertiary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.primarySurface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: AppTheme.primaryColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  // ==================== DATA PREVIEW SECTION ====================
  
  Widget _buildDataPreviewSection(DatasetModel dataset) {
    final data = dataset.data;
    final columns = dataset.columns;
    
    if (data.isEmpty || columns.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Data Preview',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppTheme.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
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
                rows: data.take(10).map((row) => DataRow(
                  cells: columns.map((col) => DataCell(
                    SizedBox(
                      width: 120,
                      child: Text(
                        row[col]?.toString() ?? 'null',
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
        const SizedBox(height: 8),
        Text(
          'Showing first ${data.length > 10 ? 10 : data.length} rows of ${dataset.rowCount} total rows',
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textTertiary,
          ),
        ),
      ],
    );
  }

  // ==================== QUICK ACTIONS SECTION ====================
  
  Widget _buildQuickActionsSection(DatasetModel? currentDataset) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Actions',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                Icons.cleaning_services_rounded,
                'Clean Data',
                AppTheme.successColor,
                () => Navigator.pushNamed(context, AppRoutes.cleaning),
                currentDataset != null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionButton(
                Icons.analytics_rounded,
                'Analyze',
                AppTheme.infoColor,
                () => Navigator.pushNamed(context, AppRoutes.analytics),
                currentDataset != null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                Icons.upload_file_rounded,
                'Upload',
                AppTheme.primaryColor,
                () => Navigator.pushNamed(context, AppRoutes.dataUpload),
                true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionButton(
                Icons.model_training_rounded,
                'Predict',
                AppTheme.secondaryColor,
                () => Navigator.pushNamed(context, AppRoutes.prediction),
                currentDataset != null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButton(
    IconData icon,
    String label,
    Color color,
    VoidCallback onPressed,
    bool enabled,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: enabled ? color.withValues(alpha: 0.1) : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: enabled ? color.withValues(alpha: 0.3) : Colors.grey.shade200,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: enabled ? color : Colors.grey.shade400,
                size: 24,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: enabled ? color : Colors.grey.shade400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== HELPER METHODS ====================
  
  IconData _getFileIcon(String type) {
    switch (type.toLowerCase()) {
      case 'csv':
        return Icons.table_chart_rounded;
      case 'json':
        return Icons.data_object_rounded;
      case 'excel':
        return Icons.grid_on_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    
    if (diff.inDays == 0) {
      return 'Today';
    } else if (diff.inDays == 1) {
      return 'Yesterday';
    } else if (diff.inDays < 7) {
      return '${diff.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}
